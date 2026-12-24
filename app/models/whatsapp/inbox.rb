module Whatsapp
  class Inbox
    def initialize(tenant)
      @tenant = tenant
    end

    def messages
      tenant.whatsapp_messages.evolution
    end

    def latest_messages(*filters)
      filtered = filters.reduce(messages) { |scope, matching| scope.by_conversation_key_in(matching) }

      Message.from(filtered.latest_by_conversation, :whatsapp_messages).preload(:copilot_message).order(sent_at: :desc, id: :desc)
    end

    def conversations(page_messages)
      keys = page_messages.map(&:conversation_key)
      contacts = tenant.copilot_contacts.where(phone: keys).index_by(&:phone)
      names = sender_names(keys)
      keys_with_error = messages.by_conversation_key(keys).with_error.distinct.pluck(Message::CONVERSATION_KEY).to_set

      page_messages.zip(keys).map do |message, key|
        Conversation.new(key, messages:, contact: contacts[key], last_message: message, sender_name: names[key], with_error: keys_with_error.include?(key))
      end
    end

    def find(id)
      Conversation.find(messages, tenant.copilot_contacts, id)
    end

    private

    attr_reader :tenant

    def sender_names(keys)
      messages.received.by_conversation_key(keys).where.not(sender_name: [nil, '']).latest_by_conversation.to_h do |message|
        [message.conversation_key, message.sender_name]
      end
    end
  end
end
