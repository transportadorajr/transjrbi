module Admin
  module IpBlocks
    class PurgeExpiredCommand
      class << self
        delegate :call, to: :new
      end

      def call
        IpBlock.expired.delete_all
      end
    end
  end
end
