module Dashboard
  class DriverAvailability
    STATUSES = %i[available trip day_off leave vacation].freeze

    Row = Data.define(:employee, :status, :trip, :entry, :vacation, :last_trip_at) do
      def inconsistent?
        trip.present? && status != :trip
      end
    end

    attr_reader :date

    class << self
      def statuses
        STATUSES.index_by { |status| I18n.t(status, scope: 'driver_availabilities.statuses') }
      end
    end

    def initialize(tenant:, date: nil)
      @tenant = tenant
      @date = parse_date(date)
    end

    def employees
      admitted_on = Employee.arel_table[:admitted_on]

      tenant.employees.activated.where(dismissed_on: nil).by_area_type(JobPosition.area_types[:driver])
        .where(admitted_on.eq(nil).or(admitted_on.lteq(date))).preload(:driver)
    end

    def unlinked_on_trip_count
      known_codes = tenant.employees.activated.joins(:driver).pluck(Driver.arel_table[:code]) + tenant.excluded_drivers.pluck(:code)

      (WorkSchedules::CurrentTripsCommand.call(tenant, nil, date).keys - known_codes).size
    end

    def rows(employees)
      employees = employees.to_a
      ids = employees.map(&:id)
      codes = employees.filter_map(&:driver_code)
      entries = entries_for(ids)
      vacations = vacations_for(ids)
      trips = WorkSchedules::CurrentTripsCommand.call(tenant, codes, date)
      last_trips = last_trips_for(codes)

      employees.map do |employee|
        entry = entries[employee.id]
        vacation = vacations[employee.id]
        trip = trips[employee.driver_code]

        Row.new(employee:, status: status_for(entry, vacation, trip), trip:, entry:, vacation:, last_trip_at: last_trips[employee.driver_code])
      end
    end

    def with_status(rows, status)
      status = STATUSES.find { |kind| kind.to_s == status.to_s }
      return rows if status.nil?

      rows.select { |row| row.status == status }
    end

    def counts(rows)
      STATUSES.index_with { |status| rows.count { |row| row.status == status } }.merge(total: rows.size)
    end

    private

    attr_reader :tenant

    def parse_date(date)
      Date.iso8601(date.to_s)
    rescue Date::Error
      Date.current
    end

    def status_for(entry, vacation, trip)
      if vacation then :vacation
      elsif entry then entry.kind_type.to_sym
      elsif trip then :trip
      else :available
      end
    end

    def entries_for(ids)
      tenant.work_schedule_days.where(employee_id: ids, date:).preload(:city).index_by(&:employee_id)
    end

    def vacations_for(ids)
      tenant.vacations.where(employee_id: ids).overlapping(date..date).order(:start_on).index_by(&:employee_id)
    end

    def last_trips_for(codes)
      return {} if codes.empty?

      manifests = Atua::Manifest.arel_table

      Atua::ManifestDocument.active.where(tenant:).joins(:manifest, :transport_document)
        .merge(Atua::Manifest.trips)
        .merge(Atua::TransportDocument.active.not_canceled.where(driver_code: codes))
        .where(manifests[:closed_at].lteq(date.end_of_day))
        .group(Atua::TransportDocument.arel_table[:driver_code])
        .maximum(manifests[:closed_at])
    end
  end
end
