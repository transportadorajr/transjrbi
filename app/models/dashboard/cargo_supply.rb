module Dashboard
  class CargoSupply
    KINDS = %i[arriving available].freeze

    Row = Data.define(:kind, :driver_code, :driver_name, :employee, :plate, :truck_group, :destination_city, :destination_state, :macro_region,
                      :trip_started_on, :shipment, :position, :position_city) do
      def forwardable?
        employee.present? && shipment.nil?
      end

      def arriving?
        kind == :arriving
      end

      def estimated_arrival_at
        position&.estimated_arrival_at
      end
    end

    attr_reader :date

    def initialize(tenant:, macro_region_id: nil, date: Date.current)
      @tenant = tenant
      @macro_region_id = macro_region_id.presence
      @date = date
    end

    def region_ids
      @region_ids ||= macro_region_id ? [macro_region_id.to_i] : base_region_ids
    end

    def rows
      @rows ||= arriving_rows.sort_by { |row| arrival_order(row) } +
        available_rows.sort_by { |row| row.driver_name.to_s }
    end

    def row_for(employee)
      rows.find { |row| row.employee == employee }
    end

    def to_allocate_count
      rows.count { |row| row.shipment.nil? }
    end

    def compatible_shipments(row)
      shipments = tenant.cargo_shipments.open.loading_from(date.iso8601).preload(:origin_city).order(:loading_on, :id)
      regions = row.macro_region ? [row.macro_region.id] : region_ids
      regions.any? ? shipments.where(origin_city: tenant.cities.where(macro_region_id: regions)) : shipments
    end

    private

    attr_reader :tenant, :macro_region_id

    def base_region_ids
      tenant.cities.activated.base.where.not(macro_region_id: nil).distinct.pluck(:macro_region_id)
    end

    def arriving_rows
      @arriving_rows ||= trips_in_regions.map do |trip|
        Row.new(kind: :arriving, driver_code: trip.driver_code, driver_name: trip.driver_name, employee: trip.employee, plate: trip.plate,
                truck_group: trip.truck_group, destination_city: trip.destination_city, destination_state: trip.destination_state,
                macro_region: trip.macro_region, trip_started_on: trip.started_on, shipment: shipments_by_employee[trip.employee&.id],
                position: trip.position, position_city: position_city_for(trip.position))
      end
    end

    def trips_in_regions
      trips = FleetTrips.new(tenant:, date:).all
      region_ids.any? ? trips.select { |trip| region_ids.include?(trip.macro_region&.id) } : trips
    end

    def available_rows
      availability = DriverAvailability.new(tenant:, date: date.iso8601)
      arriving_ids = arriving_rows.filter_map { |row| row.employee&.id }

      availability.rows(availability.employees.where.not(id: arriving_ids)).select { |row| row.status == :available }.map do |row|
        Row.new(kind: :available, driver_code: row.employee.driver_code, driver_name: row.employee.display_name, employee: row.employee,
                plate: nil, truck_group: nil, destination_city: nil, destination_state: nil, macro_region: nil, trip_started_on: nil,
                shipment: shipments_by_employee[row.employee.id], position: nil, position_city: nil)
      end
    end

    def position_city_for(position)
      return if position&.city.nil?

      names = city_names_by_tracker_key.fetch([tracker_key(position.city), position.state], [])
      names.one? ? names.first : position.city
    end

    def city_names_by_tracker_key
      @city_names_by_tracker_key ||= tenant.cities.pluck(:name, :state).group_by { |name, state| [tracker_key(name), state] }
        .transform_values { |cities| cities.map(&:first) }
    end

    def tracker_key(name)
      name.upcase.gsub(/[^A-Z]/, '')
    end

    def arrival_order(row)
      [row.estimated_arrival_at ? 0 : 1, row.estimated_arrival_at || Time.zone.at(0), row.trip_started_on || date, row.driver_name.to_s]
    end

    def shipments_by_employee
      @shipments_by_employee ||= tenant.cargo_shipments.not_canceled.where.not(employee_id: nil).loading_from(date.iso8601)
        .order(:loading_on, :id).group_by(&:employee_id).transform_values(&:first)
    end
  end
end
