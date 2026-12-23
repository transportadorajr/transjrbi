module Copilot
  class PurgeExpiredConversationsJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform
      PurgeExpiredConversationsCommand.call
    end
  end
end
