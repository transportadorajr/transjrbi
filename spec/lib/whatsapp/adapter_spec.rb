require 'rails_helper'

RSpec.describe Whatsapp::Adapter do
  let!(:account) { create(:whatsapp_account, api_token: 'shared-token', admin_token: 'admin-token', url: 'https://whatsapp.example.test') }
  let(:tenant) { account.tenant }
  let(:client) { instance_double(RiverWhatsapp::Client) }
  let(:registrations_client) { instance_double(RiverWhatsapp::RegistrationsClient) }

  before do
    allow(RiverWhatsapp::Client).to receive(:new).and_return(client)
    allow(RiverWhatsapp::RegistrationsClient).to receive(:new).and_return(registrations_client)
  end

  it 'uses the river-whatsapp provider' do
    expect(described_class.for(tenant).provider).to eq(:river_whatsapp)
    expect(described_class.for(nil).provider).to eq(:river_whatsapp)
  end

  it 'uses the provider it receives over the one of the tenant' do
    expect(described_class.for(tenant, provider: :evolution).provider).to eq(:evolution)
  end

  context 'with a tenant on the Evolution API' do
    let!(:evolution_account) { create(:evolution_account, tenant:) }
    let(:send_url) { 'https://whatsapp.example.test/message/sendText/copiloto-jr' }

    before { tenant.update!(whatsapp_provider_type: :evolution) }

    it 'sends through the instance and records the message with the provider and the external id' do
      stub_request(:post, send_url).to_return(status: 201, body: { key: { id: 'BAE5F2A1' }, status: 'PENDING' }.to_json)

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }.to change(Whatsapp::Message.sent, :count).by(1)
      expect(Whatsapp::Message.last).to have_attributes(
        tenant:, device: nil, provider_type: 'evolution', status_type: 'sent', external_id: 'BAE5F2A1', phone: '5511999999999', body: 'Olá!',
      )
      expect(WebMock).to have_requested(:post, send_url).with(headers: { 'apikey' => 'instance-token' }).once
      expect(RiverWhatsapp::Client).not_to have_received(:new)
    end

    it 'records a refused message as failed' do
      stub_request(:post, send_url).to_return(status: 400, body: { status: 400, error: 'Bad Request' }.to_json)

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }.to raise_error(Whatsapp::RequestError)
      expect(Whatsapp::Message.last).to have_attributes(provider_type: 'evolution', status_type: 'failed')
    end

    it 'records a message as unknown when the read times out' do
      stub_request(:post, send_url).to_raise(Net::ReadTimeout)

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }.to raise_error(Whatsapp::UnknownDeliveryError)
      expect(Whatsapp::Message.last).to have_attributes(provider_type: 'evolution', status_type: 'unknown')
    end

    context 'with a device' do
      let!(:device) { create(:whatsapp_device, api_token: 'device-token', user: create(:user, tenant:)) }

      it 'keeps sending from the number of the device through river-whatsapp' do
        allow(client).to receive(:send_message).and_return(Whatsapp::Result.new(success: true))

        described_class.for(tenant, device:).send_message(phone: '5511999999999', text: 'Olá!')

        expect(client).to have_received(:send_message)
        expect(Whatsapp::Message.last).to have_attributes(device:, provider_type: 'river_whatsapp', status_type: 'sent')
      end
    end
  end

  describe '#send_message' do
    let(:result) { Whatsapp::Result.new(success: true, message: 'Message sent') }

    before { allow(client).to receive(:send_message).and_return(result) }

    it 'sends from the shared number of the account of the tenant and returns the result' do
      expect(described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!')).to eq(result)

      expect(RiverWhatsapp::Client).to have_received(:new).with(api_token: 'shared-token', url: 'https://whatsapp.example.test')
      expect(client).to have_received(:send_message).with(phone: '5511999999999', text: 'Olá!')
    end

    it 'records an accepted message as sent' do
      freeze_time do
        expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }.to change(Whatsapp::Message.sent, :count).by(1)

        expect(Whatsapp::Message.last).to have_attributes(
          tenant:, device: nil, provider_type: 'river_whatsapp', status_type: 'sent', phone: '5511999999999', body: 'Olá!',
          content_type: 'conversation', external_id: nil, error_message: nil, sent_at: Time.current
        )
      end
    end

    it 'records the external id returned by the provider' do
      allow(client).to receive(:send_message).and_return(Whatsapp::Result.new(success: true, external_id: 'message-1'))

      described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!')

      expect(Whatsapp::Message.last).to have_attributes(status_type: 'sent', external_id: 'message-1')
    end

    it 'records the message as pending before calling the provider' do
      allow(client).to receive(:send_message) do
        expect(Whatsapp::Message.last).to have_attributes(status_type: 'pending', phone: '5511999999999', body: 'Olá!')
        result
      end

      described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!')

      expect(client).to have_received(:send_message)
    end

    it 'records a refused message as failed with the error' do
      allow(client).to receive(:send_message).and_raise(Whatsapp::RequestError, 'A API do WhatsApp recusou a requisição')

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }
        .to raise_error(Whatsapp::RequestError).and change(Whatsapp::Message.sent, :count).by(1)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'failed', error_message: 'A API do WhatsApp recusou a requisição')
    end

    it 'records a message as unknown when the read times out' do
      allow(client).to receive(:send_message).and_raise(Whatsapp::UnknownDeliveryError, 'Net::ReadTimeout')

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }
        .to raise_error(Whatsapp::UnknownDeliveryError).and change(Whatsapp::Message.sent, :count).by(1)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'unknown', error_message: 'Net::ReadTimeout')
    end

    it 'keeps a single message across the attempts of the same delivery' do
      allow(client).to receive(:send_message).and_raise(Whatsapp::UnavailableError, 'indisponível')
      adapter = described_class.for(tenant)

      expect { adapter.send_message(phone: '5511999999999', text: 'Olá!', delivery_id: 'job-1') }.to raise_error(Whatsapp::UnavailableError)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'failed', error_message: 'indisponível', delivery_id: 'job-1')

      allow(client).to receive(:send_message).and_return(result)

      expect { adapter.send_message(phone: '5511999999999', text: 'Olá!', delivery_id: 'job-1') }.not_to change(Whatsapp::Message, :count)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'sent', error_message: nil)
    end

    context 'with a device' do
      let!(:device) { create(:whatsapp_device, api_token: 'device-token', user: create(:user, tenant:)) }

      it 'sends from the number of the device' do
        described_class.for(nil, device:).send_message(phone: '5511999999999', text: 'Olá!')

        expect(RiverWhatsapp::Client).to have_received(:new).with(api_token: 'device-token', url: 'https://whatsapp.example.test')
        expect(Whatsapp::Message.last).to have_attributes(device:, tenant:, status_type: 'sent')
      end
    end

    context 'without the admin token' do
      let!(:account) { create(:whatsapp_account, api_token: 'shared-token', admin_token: nil, url: 'https://whatsapp.example.test') }

      it 'sends the message without the registrations client' do
        described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!')

        expect(RiverWhatsapp::RegistrationsClient).not_to have_received(:new)
      end
    end

    it 'raises the error of the client' do
      allow(client).to receive(:send_message).and_raise(Whatsapp::UnavailableError)

      expect { described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!') }.to raise_error(Whatsapp::UnavailableError)
    end

    context 'with a tenant without the account' do
      let!(:other_tenant) { create(:tenant) }

      it 'refuses to send the message' do
        expect { described_class.for(other_tenant).send_message(phone: '5511999999999', text: 'Olá!') }
          .to raise_error(Whatsapp::ConfigurationError).and not_change(Whatsapp::Message, :count)
      end
    end
  end

  describe '#show_typing' do
    before { allow(RiverWhatsapp::Client).to receive(:new).and_call_original }

    it 'does nothing on river-whatsapp' do
      expect(described_class.for(tenant).show_typing(phone: '5511999999999', duration: 2)).to be_nil
      expect(WebMock).not_to have_requested(:any, /./)
    end

    context 'with an Evolution API account' do
      let!(:evolution_account) { create(:evolution_account, tenant:) }

      it 'asks the instance to show it' do
        request = stub_request(:post, 'https://whatsapp.example.test/chat/sendPresence/copiloto-jr').to_return(status: 201, body: '{}')

        described_class.for(tenant, provider: :evolution).show_typing(phone: '5511999999999', duration: 2)

        expect(request).to have_been_requested.once
      end
    end
  end

  describe '#receive_message' do
    let(:incoming_message) do
      Whatsapp::IncomingMessage.new(
        external_id: '3EB0C767D26A1D8F5B4A', sender: '5511999999999@s.whatsapp.net', phone: '5511999999999', sender_name: 'Maria',
        content_type: 'conversation', body: 'Olá!', timestamp: 1_765_459_200
      )
    end

    it 'records a received message with the tenant and the provider' do
      expect { described_class.for(tenant).receive_message(incoming_message) }.to change(Whatsapp::Message.received, :count).by(1)

      expect(Whatsapp::Message.last).to have_attributes(
        tenant:, device: nil, provider_type: 'river_whatsapp', status_type: nil, external_id: '3EB0C767D26A1D8F5B4A',
        sender: '5511999999999@s.whatsapp.net', body: 'Olá!', sent_at: Time.zone.at(1_765_459_200)
      )
      expect(RiverWhatsapp::Client).not_to have_received(:new)
    end
  end

  describe '#connection and #qr_code' do
    let!(:device) { create(:whatsapp_device, api_token: 'device-token', user: create(:user, tenant:)) }

    it 'returns the connection and the QR code of the device from a single client' do
      allow(client).to receive_messages(connection: Whatsapp::Connection.new(status: :qr), qr_code: Whatsapp::QrCode.new(code: '2@code'))
      adapter = described_class.for(tenant, device:)

      expect(adapter.connection).to have_attributes(status: :qr)
      expect(adapter.qr_code).to have_attributes(code: '2@code')
      expect(RiverWhatsapp::Client).to have_received(:new).with(api_token: 'device-token', url: 'https://whatsapp.example.test').once
    end
  end

  describe '#register_device and #unregister_device' do
    let(:registration) { Whatsapp::Registration.new(external_id: 'client-1', api_token: 'device-token') }

    before { allow(registrations_client).to receive_messages(create: registration, delete: nil) }

    it 'registers the device with the admin token of the account and returns the registration' do
      adapter = described_class.for(tenant)

      expect(adapter.register_device(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp')).to eq(registration)
      expect(registrations_client).to have_received(:create).with(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp')
      expect(RiverWhatsapp::RegistrationsClient).to have_received(:new)
        .with(api_token: 'admin-token', url: 'https://whatsapp.example.test', webhook_token: 'webhook-token')
    end

    it 'removes the device from the API' do
      described_class.for(tenant).unregister_device('client-1')

      expect(registrations_client).to have_received(:delete).with('client-1')
    end

    context 'without the admin token' do
      let!(:account) { create(:whatsapp_account, admin_token: nil, url: 'https://whatsapp.example.test') }

      it 'refuses to register the device' do
        expect { described_class.for(tenant).register_device(name: 'user', webhook_url: 'https://app.example.test/webhooks/whatsapp') }
          .to raise_error(Whatsapp::ConfigurationError)
      end
    end
  end
end
