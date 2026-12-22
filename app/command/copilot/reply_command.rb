module Copilot
  class ReplyCommand
    class << self
      def call(whatsapp_message, text)
        new(whatsapp_message, text).call
      end
    end

    def initialize(whatsapp_message, text)
      @whatsapp_message = whatsapp_message
      @text = text
    end

    def call
      return enqueue if message.nil?

      message.with_lock do
        next if message.answered?

        message.update!(reply_delivery_id: enqueue.job_id)
        message.conversation.update!(last_activity_at: Time.current)
      end
    end

    private

    attr_reader :whatsapp_message, :text

    def message
      whatsapp_message.copilot_message
    end

    def enqueue
      Whatsapp::SendMessageJob.perform_later(
        phone: "#{Whatsapp::SendMessageCommand::INTERNATIONAL_PREFIX}#{whatsapp_message.phone}", text:,
        tenant_id: whatsapp_message.tenant_id, provider: whatsapp_message.provider_type
      )
    end
  end
end
