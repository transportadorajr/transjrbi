module Copilot
  class AnswerMessageCommand
    class << self
      def call(whatsapp_message)
        new(whatsapp_message).call
      end
    end

    def initialize(whatsapp_message)
      @whatsapp_message = whatsapp_message
    end

    def call
      return if whatsapp_message.content_kind == :ignored
      return RefuseContactCommand.call(whatsapp_message) unless contact&.data_access?
      return if LimitContactCommand.call(contact, whatsapp_message)
      return if message.answered?

      ReplyCommand.call(whatsapp_message, answer)
      SummarizeConversationCommand.call(message.conversation, message:)
    end

    private

    attr_reader :whatsapp_message

    def contact
      return @contact if defined?(@contact)

      @contact = whatsapp_message.tenant.copilot_contacts.by_phone("#{Contact::INTERNATIONAL_PREFIX}#{whatsapp_message.phone}").first
    end

    def message
      @message ||= OpenConversationCommand.call(contact, whatsapp_message)
    end

    def answer
      return I18n.t('copilot.replies.unsupported') if whatsapp_message.content_kind == :unsupported

      media = ReadMediaCommand.call(message)
      return I18n.t("copilot.replies.#{media.failure}") if media.failure

      GenerateAnswerCommand.call(message, image_url: media.image_url)
    end
  end
end
