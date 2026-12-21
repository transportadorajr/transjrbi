module Evolution
  class ReceivedMessage < Entity
    PHONE_DOMAIN = '@s.whatsapp.net'.freeze
    HIDDEN_PHONE_DOMAIN = '@lid'.freeze
    TEXT_PATHS = [
      %w[conversation], %w[extendedTextMessage text], %w[imageMessage caption], %w[videoMessage caption], %w[documentMessage caption]
    ].freeze

    attribute :external_id, field: %w[data key id], type: :string
    attribute :sender, field: %w[data key remoteJid], type: :string
    attribute :alternative_sender, field: %w[data key remoteJidAlt], type: :string
    attribute :from_me, field: %w[data key fromMe], type: :boolean
    attribute :sender_name, field: %w[data pushName], type: :string
    attribute :content_type, field: %w[data messageType], type: :string
    attribute :timestamp, field: %w[data messageTimestamp], type: :integer
    attribute :content, field: %w[data message]

    def private_conversation?
      external_id.present? && !from_me? && sender.to_s.end_with?(PHONE_DOMAIN, HIDDEN_PHONE_DOMAIN)
    end

    def phone
      [sender, alternative_sender].find { |jid| jid.to_s.end_with?(PHONE_DOMAIN) }&.slice(/\A\d+/)
    end

    def body
      message = content || {}
      message = message.dig('ephemeralMessage', 'message') || message

      TEXT_PATHS.lazy.filter_map { |path| message.dig(*path).presence }.first
    end
  end
end
