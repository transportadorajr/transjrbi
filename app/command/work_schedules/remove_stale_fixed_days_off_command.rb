module WorkSchedules
  class RemoveStaleFixedDaysOffCommand
    class << self
      def call(tenant, from)
        new(tenant, from).call
      end
    end

    def initialize(tenant, from)
      @tenant = tenant
      @from = from
    end

    def call
      stale = weekday_days_off.reject { |day| day.date == day.employee.fixed_day_off_on(day.date.beginning_of_week(:sunday)) }
      tenant.work_schedule_days.where(id: stale.map(&:id)).delete_all if stale.any?

      stale
    end

    private

    attr_reader :tenant, :from

    def weekday_days_off
      tenant.work_schedule_days.day_off.fixed.where(date: from..).where.not(id: tenant.work_schedule_days.on_sundays.select(:id))
        .preload(employee: :job_position).order(:date, :id)
    end
  end
end
