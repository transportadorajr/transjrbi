module Whatsapp
  class EvolutionProvider
    class << self
      def for(instance)
        new(Evolution::Client.for(instance))
      end

      def incoming_message(message, instance:)
        IncomingMessage.new(
          provider: Adapter::EVOLUTION, tenant_id: instance.tenant_id, instance_id: instance.id, external_id: message.external_id,
          sender: message.sender, phone: message.phone, sender_name: message.sender_name, content_type: message.content_type,
          body: message.body, timestamp: message.timestamp
        )
      end
    end

    def initialize(client)
      @client = client
    end

    def send_message(phone:, text:)
      Result.new(success: true, external_id: client.send_text(phone:, text:).external_id)
    end

    def show_typing(phone:, duration:)
      client.show_typing(phone:, duration:)
      nil
    end

    def media(external_id)
      media = client.media(external_id)

      Media.new(content_type: media.content_type, base64: media.base64)
    end

    def connection
      Connection.new(status: client.connection_state.state || :closed)
    end

    def qr_code
      QrCode.new(code: client.qr_code.code)
    end

    def disconnect
      client.logout
      Connection.new(status: :closed)
    end

    private

    attr_reader :client
  end
end
