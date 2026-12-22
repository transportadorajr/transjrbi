module Evolution
  class Client < BaseClient
    SEND_TEXT_PATH = 'message/sendText'.freeze
    CONNECTION_STATE_PATH = 'instance/connectionState'.freeze
    CONNECT_PATH = 'instance/connect'.freeze
    LOGOUT_PATH = 'instance/logout'.freeze
    QR_CODE_SECRETS = %w[code base64 pairingCode].freeze

    class << self
      def for(tenant)
        new(api_key: Evolution.instance_token(tenant), url: Evolution.url(tenant), instance_name: Evolution.instance_name(tenant))
      end
    end

    def send_text(phone:, text:)
      body = Entity.serialize(OutgoingText.new(phone:, text:))

      SentMessage.cast(request(Net::HTTP::Post, instance_path(SEND_TEXT_PATH), body:))
    end

    def connection_state
      ConnectionState.cast(request(Net::HTTP::Get, instance_path(CONNECTION_STATE_PATH)))
    end

    def qr_code
      path = instance_path(CONNECT_PATH)
      payload = request(Net::HTTP::Get, path, response_secrets: QR_CODE_SECRETS)
      raise Whatsapp::RequestError, I18n.t('evolution.errors.rejected', path:, status: 200, message: payload['message']) if payload['error']

      QrCode.cast(payload)
    end

    def logout
      LogoutResult.cast(request(Net::HTTP::Delete, instance_path(LOGOUT_PATH)))
    end
  end
end
