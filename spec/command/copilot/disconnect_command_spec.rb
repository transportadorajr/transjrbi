require 'rails_helper'

RSpec.describe Copilot::DisconnectCommand do
  let(:logout_url) { "#{account.url}/instance/logout/copiloto-jr" }

  before { allow(Evolution::NotifyDisconnectionCommand).to receive(:call) }

  def receive_close
    Evolution::UpdateConnectionCommand.call(
      Evolution::Account.find(account.id), 'date_time' => '2026-12-21T10:00:02.000Z', 'data' => { 'state' => 'close', 'statusReason' => 401 }
    )
  end

  context 'with a connected number' do
    let!(:account) do
      create(:evolution_account, connection_status_type: :open, connection_changed_at: Time.zone.local(2026, 12, 20, 8),
                                 connection_reported_at: Time.zone.local(2026, 12, 21, 10, 0, 1))
    end

    it 'closes the session and keeps the access to the instance' do
      stub_request(:delete, logout_url).to_return(body: { status: 'SUCCESS' }.to_json)

      freeze_time do
        described_class.call(account.tenant)

        expect(account.reload).to have_attributes(
          connection_status_type: 'closed', connection_changed_at: Time.current, instance_token: 'instance-token', webhook_token: 'webhook-token',
        )
      end
      expect(WebMock).to have_requested(:delete, logout_url).with(headers: { 'apikey' => 'instance-token' }).once
    end

    it 'does not alert when the closing event arrives before the answer' do
      stub_request(:delete, logout_url).to_return do
        receive_close
        { body: { status: 'SUCCESS' }.to_json }
      end

      described_class.call(account.tenant)

      expect(account.reload).to be_connection_closed
      expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
    end

    it 'can run again without changing since when the number is disconnected' do
      stub_request(:delete, logout_url).to_return({ body: { status: 'SUCCESS' }.to_json }, { status: 400, body: { error: 'Bad Request' }.to_json })

      described_class.call(account.tenant)
      changed_at = account.reload.connection_changed_at

      expect { travel(1.minute) { described_class.call(account.tenant) } }.not_to raise_error
      expect(account.reload).to have_attributes(connection_status_type: 'closed', connection_changed_at: changed_at)
    end

    [400, 404].each do |status|
      it "treats the HTTP #{status} of an instance that is not connected as done" do
        stub_request(:delete, logout_url).to_return(status:, body: { error: 'Error' }.to_json)

        expect { described_class.call(account.tenant) }.not_to raise_error
        expect(account.reload).to be_connection_closed
      end
    end

    it 'restores the state when the session cannot be closed, so a later drop still alerts' do
      stub_request(:delete, logout_url).to_return(status: 503)

      expect { described_class.call(account.tenant) }.to raise_error(Whatsapp::UnavailableError)
      expect(account.reload).to have_attributes(connection_status_type: 'open', connection_changed_at: Time.zone.local(2026, 12, 20, 8))

      receive_close

      expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).once
    end

    it 'keeps the closed state reported while the answer was lost' do
      stub_request(:delete, logout_url).to_return do
        receive_close
        raise Net::ReadTimeout
      end

      expect { described_class.call(account.tenant) }.to raise_error(Whatsapp::RequestError)
      expect(account.reload).to be_connection_closed
    end
  end

  context 'without an instance' do
    let!(:account) { create(:evolution_account, instance_token: nil) }
    let!(:tenant_without_account) { create(:tenant) }

    it 'does nothing' do
      [account.tenant, tenant_without_account].each { |tenant| described_class.call(tenant) }

      expect(WebMock).not_to have_requested(:delete, logout_url)
    end
  end
end
