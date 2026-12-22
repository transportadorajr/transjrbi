require 'rails_helper'

RSpec.describe Copilot::CheckConnectionCommand do
  let(:state_url) { "#{account.url}/instance/connectionState/copiloto-jr" }
  let(:connect_url) { "#{account.url}/instance/connect/copiloto-jr" }

  before { stub_request(:get, connect_url).to_return(body: { code: '2@code' }.to_json) }

  def stub_state(state)
    stub_request(:get, state_url).to_return(body: { instance: { instanceName: 'copiloto-jr', state: } }.to_json)
  end

  context 'with an instance' do
    let!(:account) { create(:evolution_account, connection_status_type: :open, connection_changed_at: Time.zone.local(2026, 12, 20, 8)) }

    it 'returns the QR code while the instance waits for the scan' do
      stub_state('connecting')

      expect(described_class.call(account.tenant, qr_code: true)).to have_attributes(status: :connecting, qr_code: '2@code', since: nil)
    end

    it 'does not fetch the QR code unless it is asked for' do
      stub_state('connecting')

      expect(described_class.call(account.tenant)).to have_attributes(status: :connecting, qr_code: nil)
      expect(WebMock).not_to have_requested(:get, connect_url)
    end

    it 'does not fetch the old QR code while a lost connection is being restored' do
      account.update!(connection_status_type: :connecting, connection_lost_at: Time.current)
      stub_state('connecting')

      expect(described_class.call(account.tenant, qr_code: true)).to have_attributes(status: :reconnecting, qr_code: nil, since: account.connection_changed_at)
      expect(WebMock).not_to have_requested(:get, connect_url)
    end

    it 'informs since when the instance is connected' do
      stub_state('open')

      expect(described_class.call(account.tenant, qr_code: true)).to have_attributes(status: :open, qr_code: nil, since: account.connection_changed_at)
    end

    it 'never starts a connection of a closed instance' do
      stub_state('close')

      expect(described_class.call(account.tenant, qr_code: true)).to have_attributes(status: :closed, qr_code: nil, since: nil)
      expect(WebMock).not_to have_requested(:get, connect_url)
    end

    it 'treats an instance the API does not know as closed' do
      stub_request(:get, state_url).to_return(status: 404, body: { error: 'Not Found' }.to_json)

      expect(described_class.call(account.tenant, qr_code: true).status).to eq(:closed)
    end

    it 'raises the failures of the API' do
      stub_request(:get, state_url).to_return(status: 502)

      expect { described_class.call(account.tenant, qr_code: true) }.to raise_error(Whatsapp::UnavailableError)
    end
  end

  context 'without an instance' do
    let!(:account) { create(:evolution_account, instance_name: nil, instance_token: nil, webhook_token: nil) }

    it 'is closed without calling the API' do
      expect(described_class.call(account.tenant, qr_code: true)).to have_attributes(status: :closed, qr_code: nil)
      expect(WebMock).not_to have_requested(:get, state_url)
    end
  end
end
