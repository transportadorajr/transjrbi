module Dashboard
  class TruckDestinations
    SORT_VALUES = {
      'driver' => ->(row) { I18n.transliterate(row.driver_name.to_s).downcase },
      'arrival' => ->(row) { row.expected_on || row.started_on },
    }.freeze

    Row = Data.define(:driver_code, :driver_name, :employee, :plate, :truck_group, :city, :state, :macro_region, :started_on, :trip, :shipment,
                      :expected_on, :arrival_on, :arrival_at, :return_shipment) do
      def region_key
        return macro_region.id.to_s if macro_region

        "#{state}-#{city ? 'uncovered' : 'unknown'}"
      end

      def dated?
        expected_on.present?
      end

      def late?
        dated? && expected_on < arrival_on
      end
    end

    Region = Data.define(:key, :macro_region, :state, :rows, :undated_count, :open_shipments_count) do
      def truck_groups
        rows.group_by(&:truck_group).transform_values(&:size).sort_by { |group, count| [group ? 0 : 1, -count, group&.name.to_s] }
      end

      def days
        rows.group_by(&:arrival_on).transform_values(&:size).sort
      end

      def without_return_count
        rows.count { |row| row.return_shipment.nil? }
      end
    end

    attr_reader :period

    class << self
      def sorted(rows, column, direction)
        value = SORT_VALUES[column.to_s]
        return rows if value.nil?

        sorted = rows.sort_by.with_index { |row, index| [value.call(row), index] }
        direction.to_s == 'desc' ? sorted.reverse : sorted
      end
    end

    def initialize(tenant:, period:, truck_group_id: nil, date: Date.current)
      @tenant = tenant
      @period = period
      @truck_group_id = truck_group_id
      @date = date
    end

    def rows
      @rows ||= all_rows.select { |row| row.dated? && period.cover?(row.arrival_on) }
        .sort_by { |row| [row.arrival_on, row.arrival_at || row.arrival_on.end_of_day, row.driver_name.to_s] }
    end

    def undated_rows
      @undated_rows ||= all_rows.reject(&:dated?).sort_by { |row| [row.started_on, row.driver_name.to_s] }
    end

    def regions
      @regions ||= (rows + undated_rows).group_by(&:region_key).map { |key, grouped| region_for(key, grouped) }
        .sort_by { |region| [-region.rows.size, -region.undated_count, (region.macro_region&.name || region.state).to_s] }
    end

    private

    attr_reader :tenant, :truck_group_id, :date

    def region_for(key, grouped)
      dated, undated = grouped.partition(&:dated?)
      macro_region = grouped.first.macro_region

      Region.new(key:, macro_region:, state: grouped.first.state, rows: dated, undated_count: undated.size,
                 open_shipments_count: macro_region ? open_shipments_by_region.fetch(macro_region.id, 0) : 0)
    end

    def all_rows
      @all_rows ||= (trip_rows + shipment_rows).select { |row| truck_group_id.nil? || row.truck_group&.id == truck_group_id }
    end

    def trip_rows
      trips.map do |trip|
        shipment = fleet_shipments.carried_by(trip)

        build_row(trip:, shipment:, driver_code: trip.driver_code, driver_name: trip.driver_name, employee: trip.employee, plate: trip.plate,
                  truck_group: trip.truck_group || plate_truck_groups.for(trip.plate), city: trip.destination_city, state: trip.destination_state,
                  macro_region: trip.macro_region, started_on: trip.started_on)
      end
    end

    def shipment_rows
      fleet_shipments.upcoming.map do |shipment|
        city = shipment.destination_city
        state = shipment.destination_state

        build_row(trip: nil, shipment:, driver_code: nil, driver_name: shipment.employee.display_name, employee: shipment.employee,
                  plate: shipment.plate, truck_group: plate_truck_groups.for(shipment.plate), city:, state:,
                  macro_region: (MacroRegion.for_origin(macro_regions, city, state) if city), started_on: shipment.loading_on)
      end
    end

    def build_row(trip:, shipment:, employee:, started_on:, **attributes)
      estimated_at = trip&.position&.estimated_arrival_at
      expected_on = fleet_shipments.expected_on(trip, shipment)

      Row.new(**attributes, trip:, shipment:, employee:, started_on:, expected_on:,
                            arrival_on: expected_on && [expected_on, date].max,
                            arrival_at: (estimated_at if estimated_at && estimated_at.to_date == expected_on),
                            return_shipment: fleet_shipments.next_for(employee, carried: shipment, expected_on:, started_on:))
    end

    def trips
      @trips ||= FleetTrips.new(tenant:, date:).all.select { |trip| trip.employee || own_plates.include?(trip.plate) }
    end

    def own_plates
      @own_plates ||= tenant.atua_vehicles.own_fleet.pluck(:plate).to_set
    end

    def open_shipments_by_region
      @open_shipments_by_region ||= tenant.cargo_shipments.open.loading_from(period.first.iso8601).joins(:origin_city)
        .group(City.arel_table[:macro_region_id]).count
    end

    def macro_regions
      @macro_regions ||= tenant.macro_regions.activated.preload(:cities).to_a
    end

    def fleet_shipments
      @fleet_shipments ||= FleetShipments.new(tenant:, trips:, date:)
    end

    def plate_truck_groups
      @plate_truck_groups ||= PlateTruckGroups.new(tenant:, plates: trips.map(&:plate) + fleet_shipments.plates)
    end
  end
end
