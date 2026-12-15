module WorkSchedules
  class FixSundayDaysOffCommand
    class << self
      def call(tenant, sunday)
        new(tenant, sunday).call
      end
    end

    def initialize(tenant, sunday)
      @tenant = tenant
      @sunday = sunday
    end

    def call
      employees.filter_map do |employee|
        next if taken_ids.include?(employee.id)

        tenant.work_schedule_days.create!(employee:, date: sunday, kind_type: :day_off, city: city_for(employee), fixed: true)
      end
    end

    private

    attr_reader :tenant, :sunday

    def employees
      tenant.employees.scheduled_in(sunday..sunday).with_fixed_sunday_off.order(:id)
    end

    def taken_ids
      @taken_ids ||= Set.new(tenant.work_schedule_days.where(date: sunday).pluck(:employee_id))
        .merge(tenant.vacations.overlapping(sunday..sunday).pluck(:employee_id))
    end

    def city_for(employee)
      SuggestCityCommand.call(employee) || base_city
    end

    def base_city
      return @base_city if defined?(@base_city)

      @base_city = tenant.cities.activated.base.order(:state, :name).first
    end
  end
end
