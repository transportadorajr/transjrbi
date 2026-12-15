module WorkSchedules
  class RecalculateFixedDaysOffJob < ApplicationJob
    include GoodJob::ActiveJobExtensions::Concurrency

    queue_with_priority 1
    queue_as :default

    self.good_job_labels = [-> { tenant_label }]

    good_job_concurrency_rule(label: -> { tenant_label }, perform_limit: 1)

    def perform(tenant_id)
      tenant = Tenant.find(tenant_id)
      return unless Flipper.enabled?(Hr::FEATURE, tenant)

      today = Date.current
      RemoveStaleFixedDaysOffCommand.call(tenant, today)
      FixWeekdayDaysOffCommand.call(tenant, today.beginning_of_week(:sunday), from: today)

      coming_sunday = today.next_occurring(:sunday)
      FixSundayDaysOffCommand.call(tenant, coming_sunday)
      FixWeekdayDaysOffCommand.call(tenant, coming_sunday)
    end

    private

    def tenant_label
      "fixed-days-off:#{arguments.first}"
    end
  end
end
