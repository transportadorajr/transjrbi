require 'rails_helper'

RSpec.describe Whatsapp::DisconnectDeviceCommand do
  let(:client) { instance_double(Whatsapp::Adapter, unregister_device: nil) }

  before { allow(Whatsapp::Adapter).to receive(:for).and_return(client) }

  context 'with a registered device' do
    let!(:device) { create(:whatsapp_device, external_id: 'client-1') }
    let!(:message) { create(:whatsapp_message, device:) }

    it 'removes the client from the API and keeps the messages' do
      described_class.call(device)

      expect(Whatsapp::Adapter).to have_received(:for).with(device.tenant, device:)
      expect(client).to have_received(:unregister_device).with('client-1').once
      expect(device.reload).to have_attributes(external_id: nil, api_token: nil)
      expect(message.reload.device).to eq(device)
    end

    it 'keeps the device registered when the API fails' do
      allow(client).to receive(:unregister_device).and_raise(Whatsapp::UnavailableError)

      expect { described_class.call(device) }.to raise_error(Whatsapp::UnavailableError)
      expect(device.reload).to be_registered
    end
  end

  context 'with a disconnected device' do
    let!(:device) { create(:whatsapp_device, :disconnected) }

    it 'does not call the API' do
      described_class.call(device)

      expect(client).not_to have_received(:unregister_device)
    end
  end
end
