module Gerensat
  class SyncPositionsJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    discard_on Gerensat::Error
    after_discard { |_job, error| Rails.error.report(error) }

    def perform
      SyncPositionsCommand.call
    end
  end
end
