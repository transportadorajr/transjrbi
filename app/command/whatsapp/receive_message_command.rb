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
        message = Adapter.for(instance).receive_message(incoming_message)
        Copilot::AnswerMessageJob.perform_later(message.id) if message.previously_new_record? && answerable?(message)

        message
      end
    end

    private

    attr_reader :incoming_message

    def answerable?(message)
      instance.activated? && instance.mode_copilot? && message.phone.present? && OpenAi.configured?(message.tenant)
    end

    def instance
      @instance ||= incoming_message.instance_id ? instances.find_by(id: incoming_message.instance_id) : instances.default.first
    end

    def instances
      Evolution::Instance.where(tenant_id: incoming_message.tenant_id)
    end
  end
end
