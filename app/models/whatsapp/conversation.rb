module Whatsapp
  class Conversation
    MESSAGES_LIMIT = 50

    Page = Data.define(:messages, :earlier) do
      def earlier?
        earlier
      end

      def by_day
        messages.group_by { |message| message.sent_at.to_date }
      end
    end

    attr_reader :key, :last_message, :contact

    class << self
      def find(messages, contacts, id)
        message = messages.find(id)

        new(message.conversation_key, messages:, contact: contacts.find_by(phone: message.conversation_key))
      end
    end

    def initialize(key, messages:, contact: nil, last_message: nil, sender_name: nil, with_error: false)
      @key = key
      @messages = messages
      @contact = contact
      @last_message = last_message
      @sender_name = sender_name
      @with_error = with_error
    end

    def dom_key
      Digest::SHA256.hexdigest(key).first(16)
    end

    def name
      contact&.name || sender_name
    end

    def formatted_phone
      Copilot::Contact.new(phone: "#{Copilot::Contact::INTERNATIONAL_PREFIX}#{key}").formatted_phone unless hidden_phone?
    end

    def hidden_phone?
      key.include?('@')
    end

    def with_error?
      @with_error
    end

    def page(before: nil)
      records = own_messages
      records = records.where('(whatsapp_messages.sent_at, whatsapp_messages.id) < (?, ?)', before.sent_at, before.id) if before
      records = records.preload(:copilot_message).order(sent_at: :desc, id: :desc).limit(MESSAGES_LIMIT + 1).to_a

      Page.new(messages: records.first(MESSAGES_LIMIT).reverse, earlier: records.size > MESSAGES_LIMIT)
    end

    def find_message(id)
      own_messages.find(id)
    end

    private

    attr_reader :messages

    def own_messages
      messages.by_conversation_key(key)
    end

    def sender_name
      @sender_name ||= own_messages.received.where.not(sender_name: [nil, '']).order(sent_at: :desc, id: :desc).pick(:sender_name)
    end
  end
end
