require 'rails_helper'

RSpec.describe Whatsapp::Device do
  let!(:device) { create(:whatsapp_device, api_token: 'device-token') }

  it 'is registered only while it has a client on the API' do
    expect(device).to be_registered
    expect(build(:whatsapp_device, :disconnected)).not_to be_registered
  end

  it 'stores the API token encrypted' do
    expect(device.reload.api_token).to eq('device-token')
    expect(device.ciphertext_for(:api_token)).not_to include('device-token')
  end

  it 'allows a single device per user' do
    expect(build(:whatsapp_device, user: device.user)).not_to be_valid
  end

  it 'requires the token of a registered client' do
    expect(build(:whatsapp_device, api_token: nil)).not_to be_valid
  end

  context 'with messages' do
    before { create(:whatsapp_message, device:) }

    it 'deletes them when destroyed' do
      expect { device.destroy! }.to change(Whatsapp::Message, :count).by(-1)
    end
  end
end
