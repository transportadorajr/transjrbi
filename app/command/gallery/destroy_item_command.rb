module Gallery
  class DestroyItemCommand
    class << self
      def call(item, client:)
        new(item, client:).call
      end
    end

    def initialize(item, client:)
      @item = item
      @client = client
    end

    def call
      client.delete(key: item.key)
      item.destroy!
    end

    private

    attr_reader :item, :client
  end
end
