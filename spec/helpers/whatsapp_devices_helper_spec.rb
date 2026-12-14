require 'rails_helper'

RSpec.describe WhatsappDevicesHelper do
  def connection(status, qr_code = nil)
    Whatsapp::CheckConnectionCommand::Result.new(status:, qr_code:)
  end

  it 'chooses the partial of each connection state' do
    partials = [nil, connection(:open), connection(:qr, '2@code'), connection(:qr), connection(:connecting), connection(:closed)]
      .map { |state| helper.whatsapp_connection_partial(state) }

    expect(partials).to eq(%w[failed open qr_code connecting connecting connecting])
  end

  it 'draws the QR code as an embedded image' do
    image = Capybara.string(helper.whatsapp_qr_code_tag('2@code')).find('img')

    expect(image[:alt]).to eq('QR Code para conectar o WhatsApp')
    expect(Base64.decode64(image[:src].delete_prefix('data:image/svg+xml;base64,'))).to include('<svg')
  end
end
