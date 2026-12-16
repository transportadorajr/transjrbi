require 'rails_helper'

RSpec.describe Whatsapp::CheckConnectionCommand do
  let(:device) { build(:whatsapp_device, api_token: 'device-token') }
  let(:client) { instance_double(Whatsapp::Client, qr_code: Whatsapp::QrCode.new(code: '2@code')) }

  before { allow(Whatsapp::Client).to receive(:new).with(api_token: 'device-token', url: 'https://wpp.riversoftware.tech').and_return(client) }

  it 'returns the QR code while the device waits for the scan' do
    allow(client).to receive(:connection).and_return(Whatsapp::Connection.new(status: :qr))

    expect(described_class.call(device)).to have_attributes(status: :qr, qr_code: '2@code')
  end

  it 'does not ask for the QR code of a connected device' do
    allow(client).to receive(:connection).and_return(Whatsapp::Connection.new(status: :open))

    expect(described_class.call(device)).to have_attributes(status: :open, qr_code: nil)
    expect(client).not_to have_received(:qr_code)
  end
end
