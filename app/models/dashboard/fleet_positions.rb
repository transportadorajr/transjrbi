module Dashboard
  class FleetPositions
    SITUATIONS = %i[on_trip at_base away].freeze
    LAST_TRIP_PERIOD = 60.days
    SORT_VALUES = {
      'driver' => ->(row) { I18n.transliterate(row.driver_name).downcase if row.driver_name },
      'arrival' => ->(row) { row.arrives_at },
    }.freeze

    Row = Data.define(:plate, :driver_name, :employee, :truck_group, :position, :position_city, :macro_region, :situation, :destination_city,
                      :destination_state, :expected_on, :arrival_at, :late, :next_shipment, :maintenance, :forwardable, :current_stop) do
      def on_trip?
        situation == :on_trip
      end

      def dated?
        expected_on.present?
      end

      def arrives_at
        arrival_at || expected_on&.end_of_day
      end

      def with_shipment?
        next_shipment.present?
      end
    end

    class << self
      def situations
        SITUATIONS.index_by { |situation| I18n.t(situation, scope: 'fleet_positions.situations') }
      end

      def sorted(rows, column, direction)
        value = SORT_VALUES[column.to_s]
        return rows if value.nil?

        present, blank = rows.partition { |row| value.call(row) }
        ordered = present.sort_by.with_index { |row, index| [value.call(row), index] }
        ordered.reverse! if direction.to_s == 'desc'
        ordered + blank
      end

      def counts(rows)
        with_shipment = rows.count(&:with_shipment?)

        { total: rows.size, without_shipment: rows.size - with_shipment, with_shipment:, **SITUATIONS.index_with { |kind| rows.count { |row| row.situation == kind } } }
      end
    end

    def initialize(tenant:, date: Date.current)
      @tenant = tenant
      @date = date
    end

    def rows
      @rows ||= (trip_rows + parked_rows).sort_by { |row| [row.with_shipment? ? 1 : 0, row.on_trip? ? 1 : 0, arrival_order(row), row.driver_name.to_s, row.plate] }
    end

    private

    attr_reader :tenant, :date

    def arrival_order(row)
      row.arrives_at || (row.on_trip? ? date.next_year(100).end_of_day : date.beginning_of_day)
    end

    def trip_rows
      trips.map do |trip|
        shipment = fleet_shipments.carried_by(trip)
        expected_on = fleet_shipments.expected_on(trip, shipment)
        estimated_at = trip.position&.estimated_arrival_at
        next_shipment = fleet_shipments.next_for(trip.employee, carried: shipment, expected_on:, started_on: trip.started_on) ||
          fleet_shipments.next_for_driver(trip.employee)

        build_row(plate: trip.plate, driver_name: trip.driver_name, employee: trip.employee, position: trip.position, truck_group: trip.truck_group,
                  macro_region: trip.macro_region, situation: :on_trip, destination_city: trip.destination_city,
                  destination_state: trip.destination_state, expected_on:,
                  arrival_at: (estimated_at if estimated_at && estimated_at.to_date == expected_on), next_shipment:,
                  forwardable: trip.employee.present? && trip.macro_region.present?)
      end
    end

    def parked_rows
      parked_positions.map do |position|
        last_trip = last_trips[position.plate]
        next_shipment = fleet_shipments.next_for_truck(position.plate, last_trip:)
        document = last_documents[position.plate]
        employee = next_shipment&.employee || employees_by_code[document&.driver_code]
        city = position_cities.for(position)

        build_row(plate: position.plate, driver_name: employee&.display_name || document&.driver_name, employee:, position:, truck_group: nil,
                  macro_region: (MacroRegion.for_origin(macro_regions, city, position.state) if city),
                  situation: parked_situation(position, open_trip: document && last_trip.in_progress?),
                  destination_city: nil, destination_state: nil, expected_on: nil, arrival_at: nil, next_shipment:,
                  forwardable: available_employee_ids.include?(employee&.id))
      end
    end

    def build_row(plate:, position:, truck_group:, expected_on:, next_shipment:, forwardable:, **attributes)
      Row.new(**attributes, plate:, position:, expected_on:, next_shipment:,
                            truck_group: truck_group || plate_truck_groups.for(plate),
                            position_city: position_cities.for(position),
                            late: expected_on.present? && expected_on < date,
                            current_stop: current_stops[plate],
                            maintenance: maintenance_plates.include?(plate),
                            forwardable: forwardable && next_shipment.nil?)
    end

    def parked_situation(position, open_trip:)
      if open_trip then :on_trip
      elsif position.at_base? then :at_base
      else :away
      end
    end

    def trips
      @trips ||= FleetTrips.new(tenant:, date:).all.select { |trip| trip.employee || tractor_plates.include?(trip.plate) }
        .group_by(&:plate).values.map { |shared| shared.max_by(&:started_on) }
    end

    def parked_positions
      @parked_positions ||= tenant.vehicle_positions.where(plate: tractor_plates.to_a - trips.map(&:plate)).to_a
    end

    def tractor_plates
      @tractor_plates ||= tractors.pluck(:plate).to_set
    end

    def maintenance_plates
      @maintenance_plates ||= tractors.in_maintenance.pluck(:plate).to_set
    end

    def current_stops
      @current_stops ||= tenant.vehicle_stops.ongoing.classified.index_by(&:plate)
    end

    def tractors
      tenant.atua_vehicles.own_tractors.active
    end

    def last_trips
      @last_trips ||= tenant.atua_manifests.trips.where(plate: parked_positions.map(&:plate))
        .where(Atua::Manifest.trip_at.gteq((date - LAST_TRIP_PERIOD).beginning_of_day))
        .preload(route_documents: :transport_document).group_by(&:plate)
        .transform_values { |manifests| manifests.max_by { |manifest| [manifest.trip_on, manifest.code] } }
    end

    def last_documents
      @last_documents ||= last_trips.values.sort_by { |manifest| [manifest.trip_on, manifest.code] }.reverse
        .filter_map { |manifest| [manifest.plate, driver_document_of(manifest)] if driver_document_of(manifest) }
        .uniq { |_plate, document| document.driver_code }.to_h
        .reject { |_plate, document| traveling_driver_codes.include?(document.driver_code) }
    end

    def driver_document_of(manifest)
      manifest.route_documents.select(&:on_route?).filter_map(&:transport_document).find(&:driver_code)
    end

    def traveling_driver_codes
      @traveling_driver_codes ||= trips.to_set(&:driver_code)
    end

    def employees_by_code
      @employees_by_code ||= tenant.employees.active_drivers.joins(:driver).where(drivers: { code: last_documents.values.map(&:driver_code) })
        .preload(:driver).index_by(&:driver_code)
    end

    def available_employee_ids
      @available_employee_ids ||= begin
        availability = DriverAvailability.new(tenant:, date: date.iso8601)
        availability.rows(availability.employees).select { |row| row.status == :available }.to_set { |row| row.employee.id }
      end
    end

    def fleet_shipments
      @fleet_shipments ||= FleetShipments.new(tenant:, trips:, date:)
    end

    def plate_truck_groups
      @plate_truck_groups ||= PlateTruckGroups.new(tenant:, plates: trips.map(&:plate) + parked_positions.map(&:plate))
    end

    def position_cities
      @position_cities ||= PositionCities.new(tenant)
    end

    def macro_regions
      @macro_regions ||= tenant.macro_regions.activated.preload(:cities).to_a
    end
  end
end
