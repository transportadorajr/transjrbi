module Copilot
  class OpenConversationCommand
    IDLE_PERIOD = 12.hours

    class << self
      def call(contact, whatsapp_message)
        new(contact, whatsapp_message).call
      end
    end

    def initialize(contact, whatsapp_message)
      @contact = contact
      @whatsapp_message = whatsapp_message
    end

    def call
      return whatsapp_message.copilot_message if whatsapp_message.copilot_message

      message = create_message
      inherit_summary(message) if previous && previous != message.conversation

      message
    end

    private

    attr_reader :contact, :whatsapp_message

    def previous
      return @previous if defined?(@previous)

      @previous = contact.conversations.order(:last_activity_at, :id).last
    end

    def create_message
      Message.transaction do
        conversation = active_conversation || contact.conversations.create!(tenant: contact.tenant, started_at: Time.current, last_activity_at: Time.current)
        conversation.update!(last_activity_at: Time.current)

        whatsapp_message.create_copilot_message!(tenant: contact.tenant, conversation:)
      end
    end

    def active_conversation
      previous if previous && previous.last_activity_at > IDLE_PERIOD.ago
    end

    def inherit_summary(message)
      SummarizeConversationCommand.call(previous, message:, keep: 0)
      message.conversation.update!(summary: previous.summary)
    end
  end
end
