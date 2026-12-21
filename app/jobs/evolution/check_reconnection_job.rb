module Evolution
  class CheckReconnectionJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(account, lost_at)
      NotifyDisconnectionCommand.call(account) if account.connection_lost_at == lost_at
    end
  end
end
