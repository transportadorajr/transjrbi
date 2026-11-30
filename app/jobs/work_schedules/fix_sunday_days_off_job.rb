module WorkSchedules
  class FixSundayDaysOffJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform(sunday: nil)
      sunday = sunday.present? ? Date.iso8601(sunday.to_s) : Date.current.next_occurring(:sunday)

      Tenant.find_each do |tenant|
        FixSundayDaysOffCommand.call(tenant, sunday) if Flipper.enabled?(Hr::FEATURE, tenant)
      end
    end
  end
end
