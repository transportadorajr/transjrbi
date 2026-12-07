module Admin
  module IpBlocks
    class BlockRangeCommand
      class << self
        def call(ip, requests_count)
          new(ip, requests_count).call
        end
      end

      def initialize(ip, requests_count)
        @ip = ip
        @requests_count = requests_count
      end

      def call
        ip_block = IpBlock.create_or_find_by!(ip_range:) { |block| block.assign_attributes(block_attributes) }
        renew(ip_block) unless ip_block.previously_new_record? || ip_block.blocked?
        IpBlock.reset_cache
        ip_block
      end

      private

      attr_reader :ip, :requests_count

      def renew(ip_block)
        ip_block.update!(block_attributes.merge(blocks_count: ip_block.blocks_count + 1))
      end

      def ip_range
        IpBlock.range_for(ip)
      end

      def block_attributes
        { last_ip: ip, requests_count:, blocked_until: IpBlock::BLOCK_DURATION.from_now, unblocked_at: nil }
      end
    end
  end
end
