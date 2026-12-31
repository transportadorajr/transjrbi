module Evolution
  class UpdateConnectionJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(record, payload)
      instance = record.is_a?(Account) ? instance_of(record, payload) : record

      UpdateConnectionCommand.call(instance, payload) if instance
    end

    private

    def instance_of(account, payload)
      Instance.find_by(tenant_id: account.tenant_id, id: ConnectionUpdate.cast(payload).instance_id)
    end
  end
end
