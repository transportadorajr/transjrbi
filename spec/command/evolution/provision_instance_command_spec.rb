require 'rails_helper'

RSpec.describe Evolution::ProvisionInstanceCommand do
  let(:tenant) { account.tenant }
  let(:state_url) { 'https://whatsapp.example.test/instance/connectionState/copiloto-jr' }
  let(:create_url) { 'https://whatsapp.example.test/instance/create' }
  let(:set_webhook_url) { 'https://whatsapp.example.test/webhook/set/copiloto-jr' }
  let(:missing) { { status: 404, body: { status: 404, error: 'Not Found' }.to_json } }
  let(:existing) { { status: 200, body: { instance: { instanceName: 'copiloto-jr', state: 'connecting' } }.to_json } }
  let(:name_in_use) { { status: 403, body: { status: 403, error: 'Forbidden' }.to_json } }

  before do
    stub_request(:post, create_url).to_return(status: 201, body: { instance: { instanceName: 'copiloto-jr' }, qrcode: { code: '2@secret-code' } }.to_json)
    stub_request(:post, set_webhook_url).to_return(status: 201, body: { id: 'webhook-1', enabled: true }.to_json)
  end

  context 'with only the access to the server' do
    let!(:account) { create(:evolution_account, instance_name: nil, instance_token: nil, webhook_token: nil) }

    it 'creates the instance with the tokens saved in the account and sets the webhook' do
      stub_request(:get, state_url).to_return(missing)

      expect(described_class.call(tenant)).to eq(account)

      account.reload
      expect(account).to have_attributes(instance_name: 'copiloto-jr', instance_token: /\A\h{64}\z/, webhook_token: /\A\h{64}\z/)
      expect(account.instance_token).not_to eq(account.webhook_token)
      expect(WebMock).to have_requested(:post, create_url)
        .with(body: { instanceName: 'copiloto-jr', token: account.instance_token, integration: 'WHATSAPP-BAILEYS', qrcode: true }).once
      expect(WebMock).to(have_requested(:post, set_webhook_url).with do |request|
        webhook = JSON.parse(request.body)['webhook']
        uri = URI(webhook['url'])
        expect([uri.host, uri.path]).to eq([Rails.application.config.x.app_host, '/webhooks/evolution'])
        expect(webhook).to include('events' => %w[MESSAGES_UPSERT CONNECTION_UPDATE], 'headers' => { 'Authorization' => "Bearer #{account.webhook_token}" })
      end.once)
    end

    it 'records no token and no QR code in the requests' do
      stub_request(:get, state_url).to_return(missing)

      expect { described_class.call(tenant) }.to change(Admin::HttpRequest.evolution, :count).by(3)

      recorded = Admin::HttpRequest.evolution.map(&:attributes).to_json
      account.reload
      [account.api_key, account.instance_token, account.webhook_token, '2@secret-code'].each { |secret| expect(recorded).not_to include(secret) }
    end

    it 'neither creates nor changes an instance whose token is unknown' do
      stub_request(:get, state_url).to_return(existing)

      expect { described_class.call(tenant) }.to raise_error(Evolution::ConfigurationError, /A instância copiloto-jr já existe/)
      expect(account.reload.instance_token).to be_nil
      expect(WebMock).not_to have_requested(:post, create_url)
      expect(WebMock).not_to have_requested(:post, set_webhook_url)
    end

    it 'continues with the same token after the creation times out' do
      stub_request(:get, state_url).to_return(missing, existing)
      stub_request(:post, create_url).to_raise(Net::ReadTimeout)

      expect { described_class.call(tenant) }.to raise_error(Whatsapp::UnknownDeliveryError)
      token = account.reload.instance_token
      expect(token).to be_present

      described_class.call(Tenant.find(tenant.id))

      expect(account.reload.instance_token).to eq(token)
      expect(WebMock).to have_requested(:post, create_url).once
      expect(WebMock).to have_requested(:post, set_webhook_url).once
    end
  end

  context 'with the instance already created' do
    let!(:account) { create(:evolution_account) }

    it 'keeps the instance and the tokens and only sets the webhook again' do
      stub_request(:get, state_url).to_return(existing)

      expect { 2.times { described_class.call(tenant) } }.not_to(change { account.reload.attributes })
      expect(WebMock).not_to have_requested(:post, create_url)
      expect(WebMock).to have_requested(:post, set_webhook_url).twice
    end
  end

  context 'with the name refused by the API' do
    let!(:account) { create(:evolution_account) }

    before { stub_request(:post, create_url).to_return(name_in_use) }

    it 'sets the webhook when another run created the instance meanwhile' do
      stub_request(:get, state_url).to_return(missing, existing)

      described_class.call(tenant)

      expect(WebMock).to have_requested(:post, set_webhook_url).once
    end

    it 'raises the error when the instance still does not exist' do
      stub_request(:get, state_url).to_return(missing)

      expect { described_class.call(tenant) }.to raise_error(Whatsapp::RequestError)
      expect(WebMock).not_to have_requested(:post, set_webhook_url)
    end
  end

  context 'without the global key' do
    let!(:account) { create(:evolution_account, api_key: nil) }

    it 'raises a configuration error without calling the API' do
      expect { described_class.call(tenant) }.to raise_error(Evolution::ConfigurationError, /Chave global da API/)
      expect(WebMock).not_to have_requested(:any, /whatsapp.example.test/)
    end
  end

  context 'without an account' do
    let!(:tenant) { create(:tenant) }

    it 'raises a configuration error' do
      expect { described_class.call(tenant) }.to raise_error(Evolution::ConfigurationError, /URL da Evolution API/)
    end
  end
end
