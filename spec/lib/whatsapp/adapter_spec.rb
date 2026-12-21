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
  end

  describe '#send_message' do
    let(:result) { Whatsapp::Result.new(success: true, message: 'Message sent') }

    before { allow(client).to receive(:send_message).and_return(result) }

    it 'sends from the shared number of the account of the tenant and returns the result' do
      expect(described_class.for(tenant).send_message(phone: '5511999999999', text: 'Olá!')).to eq(result)

      expect(RiverWhatsapp::Client).to have_received(:new).with(api_token: 'shared-token', url: 'https://whatsapp.example.test')
      expect(client).to have_received(:send_message).with(phone: '5511999999999', text: 'Olá!')
    end

    context 'with a device' do
      let!(:device) { create(:whatsapp_device, api_token: 'device-token', user: create(:user, tenant:)) }

      it 'sends from the number of the device' do
        described_class.for(nil, device:).send_message(phone: '5511999999999', text: 'Olá!')

        expect(RiverWhatsapp::Client).to have_received(:new).with(api_token: 'device-token', url: 'https://whatsapp.example.test')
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
          .to raise_error(Whatsapp::ConfigurationError)
      end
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
