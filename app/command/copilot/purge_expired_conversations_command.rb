module Copilot
  class PurgeExpiredConversationsCommand
    BATCH_SIZE = 1_000

    class << self
      delegate :call, to: :new
    end

    def call
      Conversation.expired.where.missing(:messages).in_batches(of: BATCH_SIZE).delete_all
    end
  end
end
