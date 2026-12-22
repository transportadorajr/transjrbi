module Copilot
  class FailAnswerCommand
    class << self
      def call(whatsapp_message, error)
        new(whatsapp_message, error).call
      end
    end

    def initialize(whatsapp_message, error)
      @message = whatsapp_message&.copilot_message
      @error = error
    end

    def call
      Rails.error.report(error, severity: :error)
      return if message.nil? || message.answered?

      message.update!(error_message: error.message)
      ReplyCommand.call(message.whatsapp_message, I18n.t('copilot.replies.failure'))
    end

    private

    attr_reader :message, :error
  end
end
