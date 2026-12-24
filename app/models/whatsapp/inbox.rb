module Whatsapp
  class Inbox
    LETTERS = /[[:alpha:]]/

    def initialize(tenant, filter_form: ConversationFilterForm.new)
      @tenant = tenant
      @filter_form = filter_form
    end

    def latest_messages
      Message.from(filtered(messages).latest_by_conversation, :whatsapp_messages).preload(:copilot_message).order(sent_at: :desc, id: :desc)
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

    attr_reader :tenant, :filter_form

    def messages
      tenant.whatsapp_messages.evolution
    end

    def filtered(scope)
      scope = scope.by_conversation_key_in(matching_messages) if filter_form.period || filter_form.with_error
      scope = scope.by_conversation_key_in(searched_messages) if filter_form.search

      scope
    end

    def matching_messages
      matching = messages
      matching = matching.where(sent_at: filter_form.period) if filter_form.period
      matching = matching.with_error if filter_form.with_error

      matching
    end

    def searched_messages
      return searched_phones unless filter_form.search.match?(LETTERS)

      messages.by_sender_name(filter_form.search).or(messages.by_conversation_key(tenant.copilot_contacts.by_name(filter_form.search).pluck(:phone)))
    end

    def searched_phones
      digits = [filter_form.search.gsub(/\D/, ''), Copilot::Contact.normalize_phone(filter_form.search)].compact_blank.uniq

      digits.any? ? messages.by_phone_digits(digits) : messages.none
    end

    def sender_names(keys)
      messages.received.by_conversation_key(keys).where.not(sender_name: [nil, '']).latest_by_conversation.to_h do |message|
        [message.conversation_key, message.sender_name]
      end
    end
  end
end
