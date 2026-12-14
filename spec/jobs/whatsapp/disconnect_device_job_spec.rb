require 'rails_helper'

RSpec.describe Whatsapp::DisconnectDeviceJob do
  let!(:device) { create(:whatsapp_device) }

  it 'disconnects the device' do
    allow(Whatsapp::DisconnectDeviceCommand).to receive(:call)

    described_class.perform_now(device)

    expect(Whatsapp::DisconnectDeviceCommand).to have_received(:call).with(device)
  end

  it 'tries again when the API fails' do
    allow(Whatsapp::DisconnectDeviceCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { described_class.perform_now(device) }.to have_enqueued_job(described_class).with(device).once
  end
end
