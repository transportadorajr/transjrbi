require 'rails_helper'

RSpec.describe Evolution::CheckHealthCommand do
  let(:state_url) { 'https://whatsapp.example.test/instance/connectionState/copiloto-jr' }

  before do
    allow(Evolution::NotifyUnavailabilityCommand).to receive(:call)
    allow(Evolution::NotifyDisconnectionCommand).to receive(:call)
  end

  def stub_state(state)
    stub_request(:get, state_url).to_return(body: { instance: { instanceName: 'copiloto-jr', state: } }.to_json)
  end

  context 'with a connected instance' do
    let(:now) { Time.zone.local(2026, 12, 23, 10) }
    let!(:instance) do
      create(:evolution_instance, connection_status_type: :open, connection_changed_at: now - 1.day, connection_reported_at: now - 1.day)
    end

    before { travel_to(now) }

    it 'changes nothing while the API answers as recorded' do
      stub_state('open')

      expect { described_class.call(instance) }.not_to(change { instance.reload.attributes })
      expect(Evolution::NotifyUnavailabilityCommand).not_to have_received(:call)
    end

    it 'does not alert on a short failure' do
      stub_request(:get, state_url).to_return(status: 502)
      described_class.call(instance)
      stub_state('open')
      travel_to(now + 5.minutes) { described_class.call(instance) }

      expect(instance.reload).to have_attributes(health_failed_at: nil, health_notified_at: nil, connection_status_type: 'open')
      expect(Evolution::NotifyUnavailabilityCommand).not_to have_received(:call)
    end

    it 'alerts once for each outage' do
      stub_request(:get, state_url).to_timeout
      [0, 5, 10].each { |minutes| travel_to(now + minutes.minutes) { described_class.call(instance) } }

      expect(instance.reload).to have_attributes(health_failed_at: now, health_notified_at: now + 5.minutes)
      expect(Evolution::NotifyUnavailabilityCommand).to have_received(:call).with(instance, reason: a_string_including('connectionState')).once

      stub_state('open')
      travel_to(now + 15.minutes) { described_class.call(instance) }
      stub_request(:get, state_url).to_return(status: 401)
      [20, 25].each { |minutes| travel_to(now + minutes.minutes) { described_class.call(instance) } }

      expect(Evolution::NotifyUnavailabilityCommand).to have_received(:call).twice
    end

    it 'does not take the 404 of a proxy without the container for a disconnection' do
      stub_request(:get, state_url).to_return(status: 404, body: '404 page not found')
      [0, 5].each { |minutes| travel_to(now + minutes.minutes) { described_class.call(instance) } }

      expect(instance.reload).to be_connection_open
      expect(Evolution::NotifyUnavailabilityCommand).to have_received(:call).once
      expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
    end

    it 'closes the connection and alerts when the event was lost' do
      stub_state('close')
      2.times { described_class.call(instance) }

      expect(instance.reload).to have_attributes(connection_status_type: 'closed', connection_changed_at: now, connection_reported_at: now)
      expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).once
    end

    it 'follows the reconnection when the event of the drop was lost' do
      stub_state('connecting')
      described_class.call(instance)

      expect(instance.reload).to have_attributes(connection_status_type: 'connecting', connection_lost_at: now)
      expect(Evolution::CheckReconnectionJob).to have_been_enqueued.with(instance, now)
    end
  end

  context 'with an instance disconnected on purpose' do
    let!(:instance) { create(:evolution_instance, connection_status_type: :closed, connection_changed_at: 1.hour.ago) }

    it 'does not alert' do
      stub_state('close')
      described_class.call(instance)

      expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
    end

    it 'records a connection whose event was lost' do
      stub_state('open')
      described_class.call(instance)

      expect(instance.reload).to be_connection_open
    end

    it 'does not reopen a connection that is still being closed' do
      instance.update!(connection_changed_at: 10.seconds.ago)
      stub_state('open')
      described_class.call(instance)

      expect(instance.reload).to be_connection_closed
    end
  end

  context 'without a configured instance' do
    let!(:instance) { create(:evolution_instance, instance_token: nil) }
    let!(:incomplete) { create(:evolution_instance, url: nil) }

    it 'does not call the API' do
      [instance, incomplete].each { |record| described_class.call(record) }

      expect(WebMock).not_to have_requested(:any, //)
      expect(Evolution::NotifyUnavailabilityCommand).not_to have_received(:call)
    end
  end
end
