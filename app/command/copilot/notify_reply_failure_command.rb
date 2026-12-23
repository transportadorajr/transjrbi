module Copilot
  class NotifyReplyFailureCommand
    SOURCE = 'copilot.reply'.freeze
    PHONE = /\d{10,}/

    class << self
      def call(whatsapp_message, text, delivery_id:, error:)
        new(whatsapp_message, text, delivery_id:, error:).call
      end
    end

    def initialize(whatsapp_message, text, delivery_id:, error:)
      @whatsapp_message = whatsapp_message
      @text = text
      @delivery_id = delivery_id
      @error = error
    end

    def call
      return Rails.error.report(error, severity: :error) if whatsapp_message.nil?

      failure = ReplyFailedError.new(message)
      failure.set_backtrace(error.backtrace || caller)

      Rails.error.report(failure, severity: :error, context: { tenant_id: whatsapp_message.tenant_id }, source: SOURCE)
    end

    private

    attr_reader :whatsapp_message, :text, :delivery_id, :error

    def message
      I18n.t(
        'copilot.errors.reply_failed',
        message: whatsapp_message.id, tenant: whatsapp_message.tenant.trade_name, part: sent_parts + 1,
        total: SplitReplyCommand.call(text).size, reason: error.message.gsub(PHONE, '[FILTERED]')
      )
    end

    def sent_parts
      sent = Whatsapp::Message.status_sent

      sent.where(delivery_id:).or(sent.where(first_delivery_id: delivery_id)).count
    end
  end
end
