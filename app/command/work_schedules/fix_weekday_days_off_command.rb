module WorkSchedules
  class FixWeekdayDaysOffCommand
    class << self
      def call(tenant, sunday, from: nil)
        new(tenant, sunday, from:).call
      end
    end

    def initialize(tenant, sunday, from: nil)
      @tenant = tenant
      @sunday = sunday
      @from = from
    end

    def call
      employees.filter_map do |employee|
        date = employee.fixed_day_off_on(sunday)
        next unless free_day?(employee, date)

        tenant.work_schedule_days.create!(employee:, date:, kind_type: :day_off, city: city_for(employee), fixed: true)
      end
    end

    private

    attr_reader :tenant, :sunday, :from

    def week
      sunday..(sunday + (Dashboard::WorkSchedule::WEEK_LENGTH - 1))
    end

    def employees
      @employees ||= tenant.employees.scheduled_in(week).with_fixed_day_off.preload(:job_position, :driver).order(:id).to_a
    end

    def free_day?(employee, date)
      return false if from && date < from
      return false if employee.admitted_on && employee.admitted_on > date
      return false if entries.include?([employee.id, date])
      return false if days_off_count[employee.id] >= Dashboard::WorkSchedule::DAYS_OFF_PER_WEEK

      [vacation_dates, suspension_dates].none? { |dates| dates[employee.id].include?(date) } &&
        trip_dates[employee.driver_code].exclude?(date)
    end

    def employee_ids
      employees.map(&:id)
    end

    def entries
      @entries ||= Set.new(tenant.work_schedule_days.where(employee_id: employee_ids).by_period(week).pluck(:employee_id, :date))
    end

    def days_off_count
      @days_off_count ||= Hash.new(0).merge(
        tenant.work_schedule_days.day_off.where(employee_id: employee_ids).by_period(week).group(:employee_id).count,
      )
    end

    def vacation_dates
      @vacation_dates ||= tenant.vacations.where(employee_id: employee_ids).overlapping(week).pluck(:employee_id, :start_on, :end_on)
        .each_with_object(Hash.new { |hash, id| hash[id] = Set.new }) do |(employee_id, start_on, end_on), result|
          result[employee_id].merge(start_on..end_on)
        end
    end

    def suspension_dates
      @suspension_dates ||= tenant.disciplinary_actions.where(employee_id: employee_ids).suspensions_overlapping(week)
        .each_with_object(Hash.new { |hash, id| hash[id] = Set.new }) do |suspension, result|
          result[suspension.employee_id].merge(suspension.suspension_dates)
        end
    end

    def trip_dates
      @trip_dates ||= Hash.new(Set.new).merge(TripDatesCommand.call(tenant, employees.filter_map(&:driver_code), week))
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
