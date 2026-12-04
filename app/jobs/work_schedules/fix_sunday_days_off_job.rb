module WorkSchedules
  class FixSundayDaysOffJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform(sunday: nil)
      sunday = sunday.present? ? Date.iso8601(sunday.to_s) : Date.current.next_occurring(:sunday)

      Tenant.find_each do |tenant|
        next unless Flipper.enabled?(Hr::FEATURE, tenant)

        FixSundayDaysOffCommand.call(tenant, sunday)
        FixWeekdayDaysOffCommand.call(tenant, sunday)
      end
    end
  end
end
