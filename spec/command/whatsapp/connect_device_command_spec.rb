require 'rails_helper'

RSpec.describe Whatsapp::ConnectDeviceCommand do
  let!(:user) { create(:user) }
  let(:registration) { Whatsapp::Registration.new(external_id: 'client-1', api_token: 'device-token') }
  let(:client) { instance_double(Whatsapp::Adapter, register_device: registration, unregister_device: nil) }

  before { allow(Whatsapp::Adapter).to receive(:for).with(user.tenant).and_return(client) }

  it 'registers the device of the user with the webhook of the app host' do
    expect { described_class.call(user) }.to change(Whatsapp::Device, :count).by(1)

    expect(Whatsapp::Device.last).to have_attributes(user:, tenant: user.tenant, external_id: 'client-1', api_token: 'device-token')
    expect(client).to have_received(:register_device).with(name: "transjrbi-user-#{user.id}", webhook_url: 'http://app.localhost/webhooks/whatsapp').once
  end

  it 'keeps the registered device when it runs again' do
    device = described_class.call(user)

    expect { expect(described_class.call(user)).to eq(device) }.not_to change(Whatsapp::Device, :count)
    expect(client).to have_received(:register_device).once
  end

  context 'with a tenant on the Evolution API' do
    let(:registrations_client) { instance_double(RiverWhatsapp::RegistrationsClient, create: registration) }

    before do
      user.tenant.update!(whatsapp_provider_type: :evolution)
      allow(Whatsapp::Adapter).to receive(:for).with(user.tenant).and_call_original
      allow(RiverWhatsapp::RegistrationsClient).to receive(:for).with(user.tenant).and_return(registrations_client)
    end

    it 'keeps connecting the number of the user through river-whatsapp' do
      expect { described_class.call(user) }.to change(Whatsapp::Device, :count).by(1)

      expect(Whatsapp::Device.last).to have_attributes(user:, external_id: 'client-1', api_token: 'device-token')
      expect(registrations_client).to have_received(:create).once
    end
  end

  context 'with a disconnected device' do
    let!(:device) { create(:whatsapp_device, :disconnected, user:) }

    it 'reuses the device' do
      expect { described_class.call(user) }.not_to change(Whatsapp::Device, :count)
      expect(device.reload).to have_attributes(external_id: 'client-1', api_token: 'device-token')
    end

    it 'removes the extra client when another request registered the device first' do
      allow(client).to receive(:register_device) do
        Whatsapp::Device.find(device.id).update!(external_id: 'client-0', api_token: 'first-token')
        registration
      end

      described_class.call(user)

      expect(device.reload).to have_attributes(external_id: 'client-0', api_token: 'first-token')
      expect(client).to have_received(:unregister_device).with('client-1')
    end
  end
end
