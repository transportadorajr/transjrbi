module Evolution
  class ReceivedMessage < Entity
    PHONE_DOMAIN = '@s.whatsapp.net'.freeze
    HIDDEN_PHONE_DOMAIN = '@lid'.freeze

    attribute :external_id, field: %w[data key id], type: :string
    attribute :sender, field: %w[data key remoteJid], type: :string
    attribute :alternative_sender, field: %w[data key remoteJidAlt], type: :string
    attribute :from_me, field: %w[data key fromMe], type: :boolean
    attribute :sender_name, field: %w[data pushName], type: :string
    attribute :message_type, field: %w[data messageType], type: :string
    attribute :timestamp, field: %w[data messageTimestamp], type: :integer
    attribute :content, field: %w[data message], type: MessageContent

    def private_conversation?
      external_id.present? && !from_me? && sender.to_s.end_with?(PHONE_DOMAIN, HIDDEN_PHONE_DOMAIN)
    end

    def phone
      [sender, alternative_sender].find { |jid| jid.to_s.end_with?(PHONE_DOMAIN) }&.slice(/\A\d+/)
    end

    def content_type
      content&.ephemeral_type || message_type
    end

    def body
      content&.text
    end
  end
end
