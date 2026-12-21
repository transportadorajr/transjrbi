require 'rails_helper'

RSpec.describe Evolution::InstancesClient do
  let(:client) do
    described_class.new(api_key: 'global-api-key', url: 'https://whatsapp.example.test', instance_name: 'copiloto-jr', webhook_token: 'webhook-token')
  end
  let(:create_url) { 'https://whatsapp.example.test/instance/create' }
  let(:webhook_url) { 'https://whatsapp.example.test/webhook/set/copiloto-jr' }
  let(:created_payload) do
    {
      instance: { instanceName: 'copiloto-jr', instanceId: 'af6c5b7c-ee27-4f94', integration: 'WHATSAPP-BAILEYS', status: 'connecting' },
      hash: 'NEW-INSTANCE-TOKEN',
      settings: { rejectCall: false },
      qrcode: { pairingCode: 'WZYEH1YY', code: '2@y8eK+bjtEjUWy9/FOM', base64: 'data:image/png;base64,iVBORw0KGgo', count: 1 },
    }
  end
  let(:webhook_payload) do
    {
      id: 'webhook-1', url: 'https://app.example.test/webhooks/evolution', enabled: true,
      events: %w[MESSAGES_UPSERT CONNECTION_UPDATE], webhookByEvents: false, webhookBase64: false,
      headers: { Authorization: 'Bearer webhook-token' }
    }
  end

  describe '.for' do
    context 'with a configured account' do
      let!(:account) { create(:evolution_account) }

      it 'uses the global key, the URL and the instance of the account' do
        stub_request(:post, create_url).to_return(status: 201, body: created_payload.to_json)

        described_class.for(account.tenant).create

        expect(WebMock).to have_requested(:post, create_url)
          .with(body: hash_including(instanceName: 'copiloto-jr'), headers: { 'apikey' => 'global-api-key' }).once
      end
    end

    context 'without an account' do
      let!(:tenant) { create(:tenant) }

      it 'raises a configuration error' do
        expect { described_class.for(tenant) }.to raise_error(Evolution::ConfigurationError, /Chave global da API/)
      end
    end
  end

  describe '#exists?' do
    let(:state_url) { 'https://whatsapp.example.test/instance/connectionState/copiloto-jr' }

    it 'is true when the API knows the instance, asking with the global key' do
      stub_request(:get, state_url).to_return(status: 200, body: { instance: { instanceName: 'copiloto-jr', state: 'close' } }.to_json)

      expect(client.exists?).to be(true)
      expect(WebMock).to have_requested(:get, state_url).with(headers: { 'apikey' => 'global-api-key' }).once
    end

    it 'is false when the API does not find the instance' do
      stub_request(:get, state_url).to_return(status: 404, body: { status: 404, error: 'Not Found' }.to_json)

      expect(client.exists?).to be(false)
    end

    it 'raises the other errors' do
      stub_request(:get, state_url).to_return(status: 401, body: { status: 401, error: 'Unauthorized' }.to_json)

      expect { client.exists? }.to raise_error(Whatsapp::AuthenticationError)
    end
  end

  describe '#create' do
    context 'with an instance token' do
      let(:client) do
        described_class.new(api_key: 'global-api-key', url: 'https://whatsapp.example.test', instance_name: 'copiloto-jr', instance_token: 'chosen-token')
      end

      it 'creates the instance with that token' do
        stub_request(:post, create_url).to_return(status: 201, body: created_payload.to_json)

        client.create

        expect(WebMock).to have_requested(:post, create_url).with(body: hash_including(token: 'chosen-token')).once
      end

      it 'records the request without the token when the read times out' do
        stub_request(:post, create_url).to_raise(Net::ReadTimeout)

        expect { client.create }.to raise_error(Whatsapp::UnknownDeliveryError).and change(Admin::HttpRequest.evolution, :count).by(1)
        expect(Admin::HttpRequest.last.attributes.to_json).not_to include('chosen-token')
      end
    end

    it 'creates a Baileys instance with a QR code and returns its token' do
      stub_request(:post, create_url).to_return(status: 201, body: created_payload.to_json)

      created = client.create

      expect(created.token).to eq('NEW-INSTANCE-TOKEN')
      expect(created.instance).to have_attributes(
        name: 'copiloto-jr', external_id: 'af6c5b7c-ee27-4f94', integration: 'WHATSAPP-BAILEYS', status: :connecting, connecting?: true,
      )
      expect(created.qr_code).to have_attributes(code: '2@y8eK+bjtEjUWy9/FOM', pairing_code: 'WZYEH1YY')
      expect(WebMock).to have_requested(:post, create_url)
        .with(body: { instanceName: 'copiloto-jr', integration: 'WHATSAPP-BAILEYS', qrcode: true }, headers: { 'apikey' => 'global-api-key' }).once
    end

    it 'records the request without the key, the token or the QR code' do
      stub_request(:post, create_url).to_return(status: 201, body: created_payload.to_json)

      expect { client.create }.to change(Admin::HttpRequest.evolution, :count).by(1)
      expect(Admin::HttpRequest.last.attributes.to_json).not_to match(/global-api-key|NEW-INSTANCE-TOKEN|WZYEH1YY|y8eK|iVBORw0KGgo/)
    end

    it 'raises a request error when the name is already in use' do
      stub_request(:post, create_url).to_return(
        status: 403, body: { status: 403, error: 'Forbidden', response: { message: ['This name "copiloto-jr" is already in use.'] } }.to_json,
      )

      expect { client.create }.to raise_error(an_instance_of(Whatsapp::RequestError)) { |error|
        expect(error.status).to eq(403)
        expect(error.message).to eq('A Evolution API recusou a requisição em /instance/create (HTTP 403): This name "copiloto-jr" is already in use.')
      }
    end

    it 'raises an authentication error when the global key is refused' do
      stub_request(:post, create_url).to_return(status: 401, body: { status: 401, error: 'Unauthorized', response: { message: 'Unauthorized' } }.to_json)

      expect { client.create }.to raise_error(Whatsapp::AuthenticationError)
    end

    it 'raises an unavailable error when the API cannot be reached' do
      stub_request(:post, create_url).to_raise(SocketError)

      expect { client.create }.to raise_error(Whatsapp::UnavailableError)
    end
  end

  describe '#set_webhook' do
    it 'points the message and connection events to the URL, authenticated by the webhook token' do
      stub_request(:post, webhook_url).to_return(status: 201, body: webhook_payload.to_json)

      webhook = client.set_webhook(url: 'https://app.example.test/webhooks/evolution')

      expect(webhook).to have_attributes(
        external_id: 'webhook-1', url: 'https://app.example.test/webhooks/evolution', enabled?: true,
        events: %w[MESSAGES_UPSERT CONNECTION_UPDATE], by_events?: false, base64?: false
      )
      expect(WebMock).to have_requested(:post, webhook_url).with(
        body: {
          webhook: {
            enabled: true, url: 'https://app.example.test/webhooks/evolution', events: %w[MESSAGES_UPSERT CONNECTION_UPDATE],
            byEvents: false, base64: false, headers: { Authorization: 'Bearer webhook-token' }
          },
        },
        headers: { 'apikey' => 'global-api-key' },
      ).once
    end

    it 'accepts other events' do
      stub_request(:post, webhook_url).to_return(status: 201, body: webhook_payload.merge(events: %w[MESSAGES_UPSERT]).to_json)

      expect(client.set_webhook(url: 'https://app.example.test/webhooks/evolution', events: %w[MESSAGES_UPSERT]).events).to eq(%w[MESSAGES_UPSERT])
      expect(WebMock).to have_requested(:post, webhook_url).with(body: hash_including(webhook: hash_including(events: %w[MESSAGES_UPSERT]))).once
    end

    it 'records the request without the key or the webhook token' do
      stub_request(:post, webhook_url).to_return(status: 201, body: webhook_payload.to_json)

      client.set_webhook(url: 'https://app.example.test/webhooks/evolution')

      expect(Admin::HttpRequest.last.attributes.to_json).not_to match(/global-api-key|webhook-token/)
    end

    it 'raises a configuration error without calling the API when the account has no webhook token' do
      client = described_class.new(api_key: 'global-api-key', url: 'https://whatsapp.example.test', instance_name: 'copiloto-jr')

      expect { client.set_webhook(url: 'https://app.example.test/webhooks/evolution') }.to raise_error(Evolution::ConfigurationError, /Token do webhook/)
      expect(WebMock).not_to have_requested(:post, webhook_url)
    end

    it 'raises a request error with the validation messages of the API' do
      stub_request(:post, webhook_url).to_return(
        status: 400, body: { status: 400, error: 'Bad Request', response: { message: ['webhook.url is not a valid url'] } }.to_json,
      )

      expect { client.set_webhook(url: 'invalid') }.to raise_error(an_instance_of(Whatsapp::RequestError), /webhook.url is not a valid url/)
    end
  end

  describe '#inspect' do
    it 'does not expose the keys' do
      expect(client.inspect).to eq('#<Evolution::InstancesClient url=https://whatsapp.example.test instance_name=copiloto-jr api_key=[FILTERED]>')
    end
  end
end
