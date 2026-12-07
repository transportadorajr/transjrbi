module Admin
  class PurgeIpBlocksJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform
      IpBlocks::PurgeExpiredCommand.call
    end
  end
end
