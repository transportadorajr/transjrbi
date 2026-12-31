module Whatsapp
  class Adapter
    EVOLUTION = :evolution
    SENT_CONTENT_TYPE = 'conversation'.freeze

    delegate :connection, :qr_code, :disconnect, :media, :show_typing, to: :messaging_client

    class << self
      def for(instance)
        new(instance)
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def provider
      EVOLUTION
    end

    def send_message(phone:, text:, delivery_id: nil, first_delivery_id: nil)
      client = messaging_client
      message = pending_message(phone:, text:, delivery_id:, first_delivery_id:)
      result = client.send_message(phone:, text:)
      message.update!(status_type: :sent, external_id: result.external_id, error_message: nil, sent_at: Time.current)

      result
    rescue RequestError => e
      message&.update!(status_type: e.is_a?(UnknownDeliveryError) ? :unknown : :failed, error_message: e.message)
      raise
    end

    def receive_message(incoming_message)
      identity = { tenant:, evolution_instance: instance, provider_type: provider, sender: incoming_message.sender, external_id: incoming_message.external_id }

      Message.create_or_find_by!(identity) do |message|
        message.assign_attributes(
          phone: incoming_message.phone,
          sender_name: incoming_message.sender_name,
          content_type: incoming_message.content_type,
          body: incoming_message.body,
          sent_at: incoming_message.sent_at || Time.current,
        )
      end
    end

    private

    attr_reader :instance

    def tenant
      instance&.tenant
    end

    def pending_message(phone:, text:, delivery_id:, first_delivery_id:)
      message = delivery_id ? Message.find_or_initialize_by(delivery_id:) : Message.new
      message.update!(
        direction_type: :sent, origin_type: :system, tenant:, evolution_instance: instance, provider_type: provider, phone:, body: text, content_type: SENT_CONTENT_TYPE,
        sent_at: Time.current, status_type: :pending, error_message: nil, first_delivery_id:
      )
      message
    end

    def messaging_client
      @messaging_client ||= EvolutionProvider.for(instance)
    end
  end
end
