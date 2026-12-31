module Evolution
  class CheckHealthJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform
      Instance.activated.where.not(instance_token: nil).preload(tenant: :evolution_account).find_each do |instance|
        Rails.error.handle(severity: :error, context: { tenant_id: instance.tenant_id }) { CheckHealthCommand.call(instance) }
      end
    end
  end
end
