require 'rails_helper'

RSpec.describe RiverWhatsapp::RegistrationsClient do
  let(:client) { described_class.new(api_token: 'admin-token', url: 'https://whatsapp.example.test', webhook_token: 'webhook-token') }
  let(:clients_url) { 'https://whatsapp.example.test/clients' }

  describe '#create' do
    before do
      stub_request(:post, clients_url).to_return(status: 201, body: { id: 'client-1', name: 'user', apiToken: 'new-token' }.to_json)
    end

    it 'registers a client with its webhook and returns the token' do
      registration = client.create(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp')

      expect(registration).to have_attributes(external_id: 'client-1', api_token: 'new-token')
      expect(WebMock).to have_requested(:post, clients_url)
        .with(body: { name: 'user', webhookUrl: 'https://app.example.test/webhooks/whatsapp', webhookToken: 'webhook-token' },
              headers: { 'Authorization' => 'Bearer admin-token' }).once
    end

    it 'records the request without any of the tokens' do
      client.create(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp')

      expect(Admin::HttpRequest.last.attributes.to_json).not_to match(/admin-token|webhook-token|new-token/)
    end
  end

  describe '.for' do
    it 'uses the tokens and the URL of the account of the tenant' do
      account = create(:whatsapp_account, url: 'https://whatsapp.example.test')
      stub_request(:post, clients_url).to_return(status: 201, body: { id: 'client-1', name: 'user', apiToken: 'new-token' }.to_json)

      described_class.for(account.tenant).create(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp')

      expect(WebMock).to have_requested(:post, clients_url)
        .with(body: hash_including(webhookToken: 'webhook-token'), headers: { 'Authorization' => 'Bearer admin-token' }).once
    end

    it 'raises a configuration error when the tenant has no account' do
      expect { described_class.for(create(:tenant)) }.to raise_error(Whatsapp::ConfigurationError)
    end
  end

  describe '#delete' do
    it 'removes the client' do
      stub_request(:delete, "#{clients_url}/client-1").to_return(status: 204)

      client.delete('client-1')

      expect(WebMock).to have_requested(:delete, "#{clients_url}/client-1").once
    end

    it 'accepts a client that no longer exists' do
      stub_request(:delete, "#{clients_url}/client-1").to_return(status: 404, body: { error: 'Client not found' }.to_json)

      expect { client.delete('client-1') }.not_to raise_error
    end

    it 'raises the other errors' do
      stub_request(:delete, "#{clients_url}/client-1").to_return(status: 503, body: { error: 'Admin API disabled' }.to_json)

      expect { client.delete('client-1') }.to raise_error(Whatsapp::UnavailableError, /Admin API disabled/)
    end
  end
end
