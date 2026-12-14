module WhatsappDevicesHelper
  CONNECTION_FRAME_ID = 'whatsapp_connection'.freeze
  QR_CODE_OPTIONS = { module_size: 6, offset: 24, fill: 'fff', color: '000', viewbox: true, use_path: true }.freeze

  def whatsapp_device_partial(device)
    device&.registered? ? 'connection' : 'introduction'
  end

  def whatsapp_connection_partial(connection)
    return 'failed' if connection.nil?
    return 'open' if connection.status == :open

    connection.qr_code.present? ? 'qr_code' : 'connecting'
  end

  def whatsapp_qr_code_tag(code)
    svg = RQRCode::QRCode.new(code, level: :l).as_svg(**QR_CODE_OPTIONS)

    image_tag "data:image/svg+xml;base64,#{Base64.strict_encode64(svg)}", alt: t('whatsapp_connections.qr_code.image'), class: 'whatsapp-qr-code'
  end
end
