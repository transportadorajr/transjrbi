module RiverWhatsapp
  class Client < BaseClient
    STATUS_PATH = '/status'.freeze
    QR_CODE_PATH = '/qr-code'.freeze
    SEND_MESSAGE_PATH = '/send-message'.freeze

    class << self
      def for(tenant, device: nil)
        new(api_token: device ? device.api_token : Whatsapp.api_token(tenant), url: Whatsapp.url(tenant))
      end
    end

    def connection
      Whatsapp::Connection.cast(request(Net::HTTP::Get, STATUS_PATH))
    end

    def qr_code
      Whatsapp::QrCode.cast(request(Net::HTTP::Get, QR_CODE_PATH, response_secret: 'qr'))
    end

    def send_message(phone:, text:)
      Whatsapp::Result.cast(request(Net::HTTP::Post, SEND_MESSAGE_PATH, body: Entity.serialize(OutgoingMessage.new(phone:, text:))))
    end

    def show_typing(**); end
  end
end
