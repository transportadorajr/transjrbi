module Copilot
  class SummarizeConversationCommand
    KEPT_MESSAGES = 10
    MAX_MESSAGES = BuildHistoryCommand::LIMIT

    class << self
      def call(conversation, message:, keep: KEPT_MESSAGES)
        new(conversation, message:, keep:).call
      end
    end

    def initialize(conversation, message:, keep: KEPT_MESSAGES)
      @conversation = conversation
      @message = message
      @keep = keep
    end

    def call
      return if messages.empty? || (keep.positive? && messages.size < MAX_MESSAGES)

      response = OpenAi::Client.for(conversation.tenant).respond(instructions: I18n.t('copilot.summary.instructions'), input:)
      message.register_usage(response.usage)
      return if response.incomplete? || response.text.blank?

      conversation.update!(summary: response.text, summarized_at: older_messages.last.created_at)
    rescue OpenAi::Error => e
      Rails.error.report(e, severity: :error)
    end

    private

    attr_reader :conversation, :message, :keep

    def messages
      @messages ||= conversation.unsummarized_messages.preload(:whatsapp_message, :reply, :reply_continuations).to_a
    end

    def older_messages
      messages[0...(messages.size - keep)]
    end

    def input
      [OpenAi::Message.new(role: :user, content: I18n.t('copilot.summary.input', summary: conversation.summary.presence || '-', transcript:))]
    end

    def transcript
      older_messages.map { |item| I18n.t('copilot.summary.exchange', question: item.question, answer: item.reply_text || '-') }.join("\n")
    end
  end
end
