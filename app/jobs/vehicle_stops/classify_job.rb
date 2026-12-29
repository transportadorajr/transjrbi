module VehicleStops
  class ClassifyJob < ApplicationJob
    include GoodJob::ActiveJobExtensions::Concurrency

    queue_with_priority 5
    queue_as :default

    good_job_control_concurrency_with(total_limit: 1, key: -> { self.class.name })

    after_discard { |_job, error| Rails.error.report(error) }

    def perform
      Tenant.find_each do |tenant|
        Rails.error.handle(severity: :error, context: { tenant_id: tenant.id }) { ClassifyCommand.call(tenant) }
      end
    end
  end
end
