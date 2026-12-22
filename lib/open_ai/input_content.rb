module OpenAi
  class InputContent < Entity
    TEXT_TYPE = 'input_text'.freeze
    IMAGE_TYPE = 'input_image'.freeze
    HIGH_DETAIL = 'high'.freeze

    attribute :type, type: :string
    attribute :text, type: :string
    attribute :image_url, type: :string
    attribute :detail, type: :string

    class << self
      def text(text)
        new(type: TEXT_TYPE, text:)
      end

      def image(image_url)
        new(type: IMAGE_TYPE, image_url:, detail: HIGH_DETAIL)
      end
    end
  end
end
