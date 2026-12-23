module Copilot
  class BuildHistoryCommand
    LIMIT = 15

    class << self
      def call(message, image_url: nil)
        new(message, image_url:).call
      end
    end

    def initialize(message, image_url: nil)
      @message = message
      @conversation = message.conversation
      @image_url = image_url
    end

    def call
      [summary, *exchanges, question].compact
    end

    private

    attr_reader :message, :conversation, :image_url

    def summary
      return if conversation.summary.blank?

      OpenAi::Message.new(role: :user, content: I18n.t('copilot.history.summary', summary: conversation.summary))
    end

    def exchanges
      previous_messages.flat_map do |previous|
        [
          OpenAi::Message.new(role: :user, content: previous.question),
          previous.reply && OpenAi::Message.new(role: :assistant, content: previous.reply_text),
        ]
      end
    end

    def previous_messages
      conversation.unsummarized_messages.where.not(id: message.id).preload(:whatsapp_message, :reply, :reply_continuations).last(LIMIT)
    end

    def question
      return OpenAi::ImageMessage.build(text: message.question, image_url:) if image_url

      OpenAi::Message.new(role: :user, content: message.question)
    end
  end
end
