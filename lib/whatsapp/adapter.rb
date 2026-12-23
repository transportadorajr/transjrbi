module Whatsapp
  class Adapter
    RIVER_WHATSAPP = :river_whatsapp
    EVOLUTION = :evolution
    SENT_CONTENT_TYPE = 'conversation'.freeze

    delegate :connection, :qr_code, :disconnect, :media, :show_typing, to: :messaging_client

    class << self
      def for(tenant, device: nil, provider: nil)
        new(tenant: device&.tenant || tenant, device:, provider:)
      end
    end

    def initialize(tenant:, device: nil, provider: nil)
      @tenant = tenant
      @device = device
      @provider = provider
    end

    def provider
      @provider ||= device || tenant.nil? ? RIVER_WHATSAPP : tenant.whatsapp_provider_type.to_sym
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
      Message.create_or_find_by!(device:, sender: incoming_message.sender, external_id: incoming_message.external_id) do |message|
        message.assign_attributes(
          tenant:,
          provider_type: provider,
          phone: incoming_message.phone,
          sender_name: incoming_message.sender_name,
          content_type: incoming_message.content_type,
          body: incoming_message.body,
          sent_at: incoming_message.sent_at || Time.current,
        )
      end
    end

    def register_device(name:, webhook_url:)
      registrations_client.create(name:, webhook_url:)
    end

    def unregister_device(external_id)
      registrations_client.delete(external_id)
    end

    private

    attr_reader :tenant, :device

    def pending_message(phone:, text:, delivery_id:, first_delivery_id:)
      message = delivery_id ? Message.find_or_initialize_by(delivery_id:) : Message.new
      message.update!(
        direction_type: :sent, tenant:, device:, provider_type: provider, phone:, body: text, content_type: SENT_CONTENT_TYPE,
        sent_at: Time.current, status_type: :pending, error_message: nil, first_delivery_id:
      )
      message
    end

    def messaging_client
      @messaging_client ||= provider == EVOLUTION ? EvolutionProvider.for(tenant) : RiverWhatsapp::Client.for(tenant, device:)
    end

    def registrations_client
      @registrations_client ||= RiverWhatsapp::RegistrationsClient.for(tenant)
    end
  end
end
