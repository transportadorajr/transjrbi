require 'rails_helper'

RSpec.describe Evolution::CheckReconnectionJob do
  let(:lost_at) { Time.zone.local(2026, 12, 21, 10) }
  let!(:instance) { create(:evolution_instance, connection_status_type: :connecting, connection_lost_at: lost_at) }

  before { allow(Evolution::NotifyDisconnectionCommand).to receive(:call) }

  it 'alerts when the connection is still down since the same drop' do
    described_class.perform_now(instance, lost_at)

    expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).with(instance).once
  end

  it 'alerts about the default number when the check was enqueued by the previous version' do
    described_class.perform_now(instance.account, lost_at)

    expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).with(instance).once
  end

  it 'does not alert when the connection came back or dropped again later' do
    [nil, lost_at + 1.minute].each do |time|
      instance.update!(connection_lost_at: time)
      described_class.perform_now(instance, lost_at)
    end

    expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
  end
end
