module Evolution
  class UpdateConnectionJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(account, payload)
      instance = instance_of(account, ConnectionUpdate.cast(payload).instance_id)

      UpdateConnectionCommand.call(instance, payload) if instance
    end

    private

    def instance_of(account, id)
      return Instance.default_for(account.tenant) if id.nil?

      Instance.find_by(tenant_id: account.tenant_id, id:)
    end
  end
end
