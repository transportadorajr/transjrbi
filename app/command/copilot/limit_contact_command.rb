module Copilot
  class LimitContactCommand
    MINUTE_LIMIT = 10
    DAY_LIMIT = 100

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
      return if whatsapp_message.copilot_message

      exceeded_limit.tap { |limit| warn_contact(limit) if limit }
    end

    private

    attr_reader :contact, :whatsapp_message

    def exceeded_limit
      return :day if accepted_since(received_at.beginning_of_day) >= DAY_LIMIT

      :minute if accepted_since(1.minute.before(received_at)) >= MINUTE_LIMIT
    end

    def received_at
      whatsapp_message.created_at
    end

    def accepted_since(time)
      Whatsapp::Message.where(id: contact.messages.select(:whatsapp_message_id), created_at: time..received_at).count
    end

    def warn_contact(limit)
      key = "copilot/limited_contact/#{limit}/#{contact.id}#{"/#{received_at.to_date}" if limit == :day}"
      return if Rails.cache.exist?(key)

      ReplyCommand.call(whatsapp_message, I18n.t("copilot.replies.#{limit}_limit"))
      Rails.cache.write(key, true, expires_in: 1.public_send(limit))
    end
  end
end
