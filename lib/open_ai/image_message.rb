module OpenAi
  class ImageMessage < Entity
    attribute :role, type: :enum, of: { user: 'user' }
    attribute :contents, field: 'content', type: :array, of: InputContent

    class << self
      def build(text:, image_url:)
        new(role: :user, contents: [InputContent.text(text), InputContent.image(image_url)])
      end
    end
  end
end
