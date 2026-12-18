module Atua
  class ExtractOdometerCommand
    PATTERN = /(?<![[:alpha:]])KM\s*[:.]?\s*(\d{1,3}(?:\.\d{3})+|\d+)(?![\d,])/i

    class << self
      def call(text)
        new(text).call
      end
    end

    def initialize(text)
      @text = text.to_s
    end

    def call
      match = PATTERN.match(text)
      return if match.nil?

      Integer(match[1].delete('.'), 10)
    end

    private

    attr_reader :text
  end
end
