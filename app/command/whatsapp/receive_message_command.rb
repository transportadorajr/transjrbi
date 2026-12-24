module Whatsapp
  class ReceiveMessageCommand
    class << self
      def call(payload)
        new(payload).call
      end
    end

    def initialize(payload)
      @incoming_message = IncomingMessage.cast(payload)
    end

    def call
      return unless incoming_message.evolution?

      Message.transaction do
        message = Adapter.for(tenant).receive_message(incoming_message)
        Copilot::AnswerMessageJob.perform_later(message.id) if message.previously_new_record? && answerable?(message)

        message
      end
    end

    private

    attr_reader :incoming_message

    def answerable?(message)
      message.phone.present? && OpenAi.configured?(message.tenant)
    end

    def tenant
      Tenant.find_by(id: incoming_message.tenant_id) if incoming_message.tenant_id
    end
  end
end
