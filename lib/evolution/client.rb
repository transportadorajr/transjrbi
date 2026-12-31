module Evolution
  class Client < BaseClient
    SEND_TEXT_PATH = 'message/sendText'.freeze
    PRESENCE_PATH = 'chat/sendPresence'.freeze
    CONNECTION_STATE_PATH = 'instance/connectionState'.freeze
    CONNECT_PATH = 'instance/connect'.freeze
    LOGOUT_PATH = 'instance/logout'.freeze
    MEDIA_PATH = 'chat/getBase64FromMediaMessage'.freeze
    MEDIA_SECRETS = %w[base64 buffer].freeze
    QR_CODE_SECRETS = %w[code base64 pairingCode].freeze

    class << self
      def for(instance)
        new(api_key: Evolution.instance_token(instance), url: Evolution.url(instance.tenant), instance_name: Evolution.instance_name(instance))
      end
    end

    def send_text(phone:, text:)
      body = Entity.serialize(OutgoingText.new(phone:, text:))

      SentMessage.cast(request(Net::HTTP::Post, instance_path(SEND_TEXT_PATH), body:))
    end

    def show_typing(phone:, duration:)
      body = Entity.serialize(PresenceRequest.new(phone:, presence: :composing, delay: (duration * 1000).to_i))

      Presence.cast(request(Net::HTTP::Post, instance_path(PRESENCE_PATH), body:))
    end

    def media(external_id)
      body = Entity.serialize(MediaRequest.new(external_id:, convert_to_mp4: false))

      Media.cast(request(Net::HTTP::Post, instance_path(MEDIA_PATH), body:, response_secrets: MEDIA_SECRETS))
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
