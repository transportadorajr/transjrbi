module Dashboard
  class WorkSchedule
    DAYS_OFF_PER_WEEK = 2
    WEEK_START = :sunday
    WEEK_LENGTH = 7
    ALERTS = %i[few_days_off trip_week_without_day_off sunday_overdue accumulated_days_off long_without_day_off next_week_missing].freeze
    ACCUMULATED_LOOKBACK_WEEKS = 4
    ACCUMULATED_BLOCK_DAYS = 3
    NEXT_WEEK_DEADLINE_WDAY = 4
    MAX_DAYS_WITHOUT_DAY_OFF = 30
    ANY_ALERT = 'any'.freeze

    Day = Data.define(:date, :status, :city, :leave_reason_type, :entry) do
      def day_off?
        status == :day_off
      end

      def vacation?
        status == :vacation
      end
    end

    Sunday = Data.define(:status, :last_on, :due_on)

    Row = Data.define(:employee, :days, :sunday, :alerts, :days_without_day_off, :last_day_off_on) do
      def days_off_count
        days.count(&:day_off?)
      end

      def vacation_days_off_count
        days.count(&:vacation?).clamp(0, [DAYS_OFF_PER_WEEK - days_off_count, 0].max)
      end

      def covered_days_off_count
        days_off_count + vacation_days_off_count
      end

      def owed_days_off
        [DAYS_OFF_PER_WEEK - covered_days_off_count, 0].max
      end
    end

    attr_reader :week_start

    def initialize(tenant:, week: nil)
      @tenant = tenant
      @week_start = parse_week(week).beginning_of_week(WEEK_START)
    end

    def dates
      week_start..(week_start + (WEEK_LENGTH - 1))
    end

    def entry_date
      dates.cover?(Date.current) ? Date.current : week_start
    end

    def previous_week
      week_start - WEEK_LENGTH
    end

    def next_week
      week_start + WEEK_LENGTH
    end

    def employees
      tenant.employees.scheduled_in(dates).preload(:driver)
    end

    def with_alert(rows, kinds)
      kinds = Array(kinds).map(&:to_s) & [ANY_ALERT, *ALERTS.map(&:to_s)]
      return rows if kinds.empty?
      return rows.select { |row| row.alerts.any? } if kinds.include?(ANY_ALERT)

      rows.select { |row| row.alerts.intersect?(kinds.map(&:to_sym)) }
    end

    def alert_counts(rows)
      ALERTS.index_with { |kind| rows.count { |row| row.alerts.include?(kind) } }.merge(any: rows.count { |row| row.alerts.any? })
    end

    def rows(employees)
      employees = employees.to_a
      entries = entries_for(employees)
      trips = trip_dates_for(employees)
      last_sundays = last_sundays_off_for(employees)
      days_off = days_off_history_for(employees)
      next_week_entries = next_week_entries_for(employees)
      vacations = vacation_dates_for(employees)
      last_rests = last_rests_for(employees)

      employees.map do |employee|
        days = dates.map { |date| day_for(entries[[employee.id, date]], trips[employee.driver_code], date, vacations[employee.id]) }
        sunday = sunday_for(employee, last_sundays[employee.id], days.first)
        days_without_day_off = days_without_day_off(employee, last_rests[employee.id])

        alerts = alerts_for(employee, days, sunday, days_off[employee.id], next_week_entries, vacations[employee.id])
        alerts << :long_without_day_off if days_without_day_off.to_i > MAX_DAYS_WITHOUT_DAY_OFF

        Row.new(employee:, days:, sunday:, alerts: alerts.sort_by { |kind| ALERTS.index(kind) }, days_without_day_off:,
                last_day_off_on: last_rests[employee.id])
      end
    end

    def reference_date
      today = Date.current
      return if week_start > today

      [today, dates.last].min
    end

    private

    attr_reader :tenant

    def parse_week(week)
      Date.iso8601(week.to_s)
    rescue Date::Error
      Date.current
    end

    def day_for(entry, trip_dates, date, vacation_dates)
      if entry
        Day.new(date:, status: entry.kind_type.to_sym, city: entry.city, leave_reason_type: entry.leave_reason_type, entry:)
      elsif vacation_dates.include?(date)
        Day.new(date:, status: :vacation, city: nil, leave_reason_type: nil, entry: nil)
      else
        Day.new(date:, status: trip_dates&.include?(date) ? :trip : :work, city: nil, leave_reason_type: nil, entry: nil)
      end
    end

    def alerts_for(employee, days, sunday, days_off, next_week_entries, vacation_dates)
      trip_week = trip_week_without_day_off?(days)

      {
        few_days_off: !trip_week && few_days_off?(days),
        trip_week_without_day_off: trip_week,
        sunday_overdue: sunday.status == :overdue && days.none?(&:vacation?),
        accumulated_days_off: accumulated_days_off?(employee, days_off, vacation_dates),
        next_week_missing: next_week_missing?(employee, next_week_entries, vacation_dates),
      }.select { |_kind, alert| alert }.keys
    end

    def next_week_missing?(employee, next_week_entries, vacation_dates)
      return false unless next_week_deadline?

      vacation_days = next_week_dates.count { |date| vacation_dates.include?(date) }
      leaves = next_week_entries.fetch([employee.id, 'leave'], 0)
      next_week_entries.fetch([employee.id, 'day_off'], 0) < [DAYS_OFF_PER_WEEK, WEEK_LENGTH - leaves].min - vacation_days
    end

    def next_week_dates
      next_week..(next_week + (WEEK_LENGTH - 1))
    end

    def next_week_deadline?
      today = Date.current
      dates.cover?(today) && today.wday >= NEXT_WEEK_DEADLINE_WDAY
    end

    def days_without_day_off(employee, last_rest)
      return if reference_date.nil? || history_start.nil?

      first_day = [history_start, employee.admitted_on].compact.max
      [(reference_date - [last_rest, first_day - 1].compact.max).to_i, 0].max
    end

    def last_rests_for(employees)
      return {} if reference_date.nil?

      ids = employees.map(&:id)
      days_off = tenant.work_schedule_days.day_off.where(employee_id: ids).where(date: ..reference_date).group(:employee_id).maximum(:date)
      vacations = tenant.vacations.where(employee_id: ids).where(start_on: ..reference_date).group(:employee_id).maximum(:end_on)

      ids.index_with { |id| [days_off[id], vacations[id] && [vacations[id], reference_date].min].compact.max }
    end

    def trip_week_without_day_off?(days)
      return false if days.none? { |day| day.status == :trip } || days.any?(&:day_off?) || days.any?(&:vacation?)

      days.count { |day| day.status == :work } < DAYS_OFF_PER_WEEK && few_days_off?(days)
    end

    def accumulated_days_off?(employee, days_off, vacation_dates)
      return false unless dates.any? { |date| days_off_block_start?(days_off, date) }

      lookback_weeks(employee).any? do |week|
        week_dates = week..(week + (WEEK_LENGTH - 1))
        week_dates.none? { |date| days_off.include?(date) || vacation_dates.include?(date) }
      end
    end

    def days_off_block_start?(days_off, date)
      return false if days_off.include?(date - 1)

      (date..(date + (ACCUMULATED_BLOCK_DAYS - 1))).all? { |day| days_off.include?(day) }
    end

    def lookback_weeks(employee)
      first_day = [history_start, employee.admitted_on].compact.max
      return [] if first_day.nil?

      (1..ACCUMULATED_LOOKBACK_WEEKS).map { |count| week_start - (count * WEEK_LENGTH) }.select { |week| week >= first_day }
    end

    def history_start
      return @history_start if defined?(@history_start)

      @history_start = tenant.work_schedule_days.minimum(:date)
    end

    def few_days_off?(days)
      owed = [DAYS_OFF_PER_WEEK - days.count(&:day_off?) - days.count(&:vacation?), 0].max
      today = Date.current
      return false if owed.zero? || week_start > today

      days.count { |day| day.date >= today && day.status == :work } < owed
    end

    def sunday_for(employee, last_on, week_sunday)
      return Sunday.new(status: :unknown, last_on: nil, due_on: nil) if last_on.nil?

      due_on = (last_on + employee.sunday_off_interval).beginning_of_week(WEEK_START)

      Sunday.new(status: sunday_status(last_on, due_on, week_sunday), last_on:, due_on:)
    end

    def sunday_status(last_on, due_on, week_sunday)
      if last_on == week_sunday.date then :taken
      elsif due_on < week_sunday.date then :overdue
      elsif due_on == week_sunday.date then week_sunday.status == :trip ? :overdue : :due
      else :on_track
      end
    end

    def last_sundays_off_for(employees)
      tenant.work_schedule_days.day_off.on_sundays.where(employee_id: employees.map(&:id)).where(date: ..week_start)
        .group(:employee_id).maximum(:date)
    end

    def days_off_history_for(employees)
      period = (week_start - (ACCUMULATED_LOOKBACK_WEEKS * WEEK_LENGTH))..(dates.last + (ACCUMULATED_BLOCK_DAYS - 1))

      tenant.work_schedule_days.day_off.where(employee_id: employees.map(&:id)).by_period(period).pluck(:employee_id, :date)
        .each_with_object(Hash.new { |hash, id| hash[id] = Set.new }) { |(employee_id, date), result| result[employee_id] << date }
    end

    def next_week_entries_for(employees)
      return {} unless next_week_deadline?

      tenant.work_schedule_days.where(employee_id: employees.map(&:id)).by_period(next_week_dates).group(:employee_id, :kind_type).count
    end

    def vacation_dates_for(employees)
      period = (week_start - (ACCUMULATED_LOOKBACK_WEEKS * WEEK_LENGTH))..(next_week + (WEEK_LENGTH - 1))

      tenant.vacations.where(employee_id: employees.map(&:id)).overlapping(period).pluck(:employee_id, :start_on, :end_on)
        .each_with_object(Hash.new { |hash, id| hash[id] = Set.new }) do |(employee_id, start_on, end_on), result|
          result[employee_id].merge(start_on..end_on)
        end
    end

    def entries_for(employees)
      tenant.work_schedule_days.where(employee_id: employees.map(&:id)).by_period(dates).preload(:city, medical_certificate: :attachments)
        .index_by { |entry| [entry.employee_id, entry.date] }
    end

    def trip_dates_for(employees)
      WorkSchedules::TripDatesCommand.call(tenant, employees.filter_map(&:driver_code), dates)
    end
  end
end
