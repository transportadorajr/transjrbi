module Evolution
  class MessageContent < Entity
    attribute :conversation, type: :string
    attribute :extended_text, field: %w[extendedTextMessage text], type: :string
    attribute :image_caption, field: %w[imageMessage caption], type: :string
    attribute :video_caption, field: %w[videoMessage caption], type: :string
    attribute :document_caption, field: %w[documentMessage caption], type: :string
    attribute :ephemeral, field: %w[ephemeralMessage message], type: MessageContent

    def text
      [conversation, extended_text, image_caption, video_caption, document_caption].find(&:present?) || ephemeral&.text
    end
  end
end
