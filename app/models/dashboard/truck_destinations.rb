module Dashboard
  class TruckDestinations
    DAYS_LOADED_BEFORE_TRIP = 3.days
    DAYS_LOADED_AFTER_TRIP = 1.day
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
        shipment = shipments_by_trip[trip]

        build_row(trip:, shipment:, driver_code: trip.driver_code, driver_name: trip.driver_name, employee: trip.employee, plate: trip.plate,
                  truck_group: trip.truck_group || truck_group_for(trip.plate), city: trip.destination_city, state: trip.destination_state,
                  macro_region: trip.macro_region, started_on: trip.started_on)
      end
    end

    def shipment_rows
      upcoming_shipments.map do |shipment|
        city = shipment.destination_city
        state = shipment.destination_state

        build_row(trip: nil, shipment:, driver_code: nil, driver_name: shipment.employee.display_name, employee: shipment.employee,
                  plate: shipment.plate, truck_group: truck_group_for(shipment.plate), city:, state:,
                  macro_region: (MacroRegion.for_origin(macro_regions, city, state) if city), started_on: shipment.loading_on)
      end
    end

    def build_row(trip:, shipment:, employee:, started_on:, **attributes)
      estimated_at = trip&.position&.estimated_arrival_at
      expected_on = [shipment&.delivery_on, estimated_at&.to_date].compact.max

      Row.new(**attributes, trip:, shipment:, employee:, started_on:, expected_on:,
                            arrival_on: expected_on && [expected_on, date].max,
                            arrival_at: (estimated_at if estimated_at && estimated_at.to_date == expected_on),
                            return_shipment: return_shipment_for(employee, shipment, expected_on, started_on))
    end

    def return_shipment_for(employee, shipment, expected_on, started_on)
      shipments_of(employee).find do |candidate|
        next if candidate == shipment

        expected_on ? candidate.loading_on >= expected_on : candidate.loading_on > started_on
      end
    end

    def trips
      @trips ||= FleetTrips.new(tenant:, date:).all.select { |trip| trip.employee || own_plates.include?(trip.plate) }
    end

    def own_plates
      @own_plates ||= tenant.atua_vehicles.own_fleet.pluck(:plate).to_set
    end

    def shipments_by_trip
      @shipments_by_trip ||= trips.index_with { |trip| shipments_of(trip.employee).reverse.find { |shipment| same_haul?(trip, shipment) } }
    end

    def same_haul?(trip, shipment)
      shipment.destination_state == trip.destination_state &&
        shipment.loading_on.between?(trip.started_on - DAYS_LOADED_BEFORE_TRIP, trip.started_on + DAYS_LOADED_AFTER_TRIP)
    end

    def upcoming_shipments
      trips_by_employee = trips.select(&:employee).index_by { |trip| trip.employee.id }

      (shipments - shipments_by_trip.values).select do |shipment|
        trip = trips_by_employee[shipment.employee_id]
        shipment.in_progress? && (trip.nil? || shipment.loading_on > trip.started_on)
      end
    end

    def shipments
      @shipments ||= tenant.cargo_shipments.not_canceled.where.not(employee_id: nil).where(loading_on: earliest_loading_on..)
        .preload(:employee).order(:loading_on, :id).to_a
    end

    def earliest_loading_on
      ongoing = tenant.cargo_shipments.not_canceled.where.not(employee_id: nil).where(delivery_on: date..).minimum(:loading_on)

      [ongoing, trips.map(&:started_on).min, date].compact.min - DAYS_LOADED_BEFORE_TRIP
    end

    def shipments_of(employee)
      return [] if employee.nil?

      @shipments_by_employee ||= shipments.group_by(&:employee_id)
      @shipments_by_employee.fetch(employee.id, [])
    end

    def open_shipments_by_region
      @open_shipments_by_region ||= tenant.cargo_shipments.open.loading_from(period.first.iso8601).joins(:origin_city)
        .group(City.arel_table[:macro_region_id]).count
    end

    def macro_regions
      @macro_regions ||= tenant.macro_regions.activated.preload(:cities).to_a
    end

    def truck_groups
      @truck_groups ||= tenant.truck_groups.activated.order(:id).to_a
    end

    def truck_group_for(plate)
      return if plate.blank?

      by_plate = truck_groups.find { |truck_group| truck_group.plates.include?(plate) }
      by_plate || (TruckGroup.for_document(truck_groups, plate:, axles: axles_by_plate[plate]) if axles_by_plate[plate])
    end

    def axles_by_plate
      @axles_by_plate ||= tenant.atua_transport_documents.active.not_canceled.where(plate: known_plates).where.not(axles: nil)
        .select('DISTINCT ON (plate) plate, axles').order(:plate, issued_at: :desc).to_h { |document| [document.plate, document.axles] }
    end

    def known_plates
      (trips.map(&:plate) + shipments.map(&:plate)).compact_blank.uniq
    end
  end
end
