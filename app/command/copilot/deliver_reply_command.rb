module Copilot
  class DeliverReplyCommand
    TYPING_SECONDS = (1.0..3.0)

    class << self
      def call(whatsapp_message, text, delivery_id:)
        new(whatsapp_message, text, delivery_id:).call
      end
    end

    def initialize(whatsapp_message, text, delivery_id:)
      @whatsapp_message = whatsapp_message
      @text = text
      @first_delivery_id = delivery_id
    end

    def call
      SplitReplyCommand.call(text).each.with_index(1) do |part, position|
        delivery_id = position == 1 ? first_delivery_id : "#{first_delivery_id}:#{position}"
        next if Whatsapp::Message.status_sent.exists?(delivery_id:)

        show_typing
        deliver(part, delivery_id)
      end
    end

    private

    attr_reader :whatsapp_message, :text, :first_delivery_id

    delegate :tenant, :provider_type, to: :whatsapp_message

    def phone
      "#{Whatsapp::SendMessageCommand::INTERNATIONAL_PREFIX}#{whatsapp_message.phone}"
    end

    def show_typing
      Whatsapp::Adapter.for(tenant, provider: provider_type.to_sym).show_typing(phone: whatsapp_message.phone, duration: rand(TYPING_SECONDS))
    rescue Whatsapp::Error
      nil
    end

    def deliver(part, delivery_id)
      Whatsapp::SendMessageCommand.call(
        phone:, text: part, tenant:, provider: provider_type, delivery_id:,
        first_delivery_id: (first_delivery_id if delivery_id != first_delivery_id)
      )
    end
  end
end
