module Whatsapp
  class EchoMessageCommand
    FEATURE = :evolution_echo

    class << self
      def call(message)
        new(message).call
      end
    end

    def initialize(message)
      @message = message
    end

    def call
      return unless echoable?

      SendMessageJob.perform_later(
        phone: "#{SendMessageCommand::INTERNATIONAL_PREFIX}#{message.phone}",
        text: I18n.t('whatsapp.echo.text', text: message.body),
        tenant_id: message.tenant_id,
      )
    end

    private

    attr_reader :message

    def echoable?
      message.evolution? && message.phone.present? && message.body.present? &&
        message.tenant.whatsapp_provider_type == message.provider_type && Flipper.enabled?(FEATURE, message.tenant)
    end
  end
end
