module Copilot
  class SplitReplyCommand
    LIMIT = 500
    MAX_PARTS = 4
    MIN_LENGTH = 150
    SEPARATORS = ["\n\n", "\n", /(?<=[.!?…])\s/, /\s/].freeze

    class << self
      def call(text)
        new(text).call
      end
    end

    def initialize(text)
      @remaining = text.to_s.strip
    end

    def call
      parts = []
      parts << next_part while remaining.length > LIMIT && parts.size < MAX_PARTS - 1

      [*parts, remaining]
    end

    private

    attr_reader :remaining

    def next_part
      index = cut_index
      part = remaining[0...index].rstrip
      @remaining = remaining[index..].lstrip

      part
    end

    def cut_index
      SEPARATORS.filter_map { |separator| remaining.rindex(separator, LIMIT) }.find { |index| index >= MIN_LENGTH } || LIMIT
    end
  end
end
