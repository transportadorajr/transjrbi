module Evolution
  class CheckHealthJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform
      Account.where.not(instance_token: nil).preload(:tenant).find_each do |account|
        Rails.error.handle(severity: :error, context: { tenant_id: account.tenant_id }) { CheckHealthCommand.call(account) }
      end
    end
  end
end
