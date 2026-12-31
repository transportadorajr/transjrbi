module Evolution
  class CheckReconnectionJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(record, lost_at)
      instance = record.is_a?(Account) ? Instance.default_for(record.tenant) : record

      NotifyDisconnectionCommand.call(instance) if instance&.connection_lost_at == lost_at
    end
  end
end
