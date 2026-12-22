module Copilot
  class RefuseContactCommand
    PERIOD = 24.hours

    class << self
      def call(whatsapp_message)
        new(whatsapp_message).call
      end
    end

    def initialize(whatsapp_message)
      @whatsapp_message = whatsapp_message
    end

    def call
      return if Rails.cache.exist?(cache_key)

      ReplyCommand.call(whatsapp_message, I18n.t('copilot.replies.unregistered'))
      Rails.cache.write(cache_key, true, expires_in: PERIOD)
    end

    private

    attr_reader :whatsapp_message

    def cache_key
      "copilot/refused_contact/#{whatsapp_message.tenant_id}/#{whatsapp_message.phone}"
    end
  end
end
