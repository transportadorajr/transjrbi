module Dashboard
  class FleetShipments
    DAYS_LOADED_BEFORE_TRIP = 3.days
    DAYS_LOADED_AFTER_TRIP = 1.day

    def initialize(tenant:, trips:, date: Date.current)
      @tenant = tenant
      @trips = trips
      @date = date
    end

    def carried_by(trip)
      shipments_by_trip[trip]
    end

    def expected_on(trip, shipment)
      [shipment&.delivery_on, trip&.position&.estimated_arrival_at&.to_date].compact.max
    end

    def next_for(employee, carried:, expected_on:, started_on:)
      shipments_of(employee).find do |candidate|
        next if candidate == carried

        expected_on ? candidate.loading_on >= expected_on : candidate.loading_on > started_on
      end
    end

    def next_for_driver(employee)
      upcoming_for_driver(employee).first
    end

    def next_for_truck(plate, last_trip: nil)
      upcoming_for_truck(plate, last_trip:).first
    end

    def upcoming_for_driver(employee, last_trip: nil)
      return [] if employee.nil?

      loaded_after_trip(last_trip, upcoming.select { |shipment| shipment.employee_id == employee.id })
    end

    def upcoming_for_truck(plate, last_trip: nil)
      loaded_after_trip(last_trip, upcoming.select { |shipment| shipment.plate == plate })
    end

    def upcoming
      @upcoming ||= (shipments - shipments_by_trip.values).select do |shipment|
        trip = trips_by_employee_id[shipment.employee_id]
        shipment.in_progress? && (trip.nil? || shipment.loading_on > trip.started_on)
      end
    end

    def plates
      shipments.map(&:plate)
    end

    private

    attr_reader :tenant, :trips, :date

    def loaded_after_trip(last_trip, candidates)
      last_trip ? candidates.select { |shipment| loaded_after?(last_trip, shipment) } : candidates
    end

    def shipments_by_trip
      @shipments_by_trip ||= trips.index_with do |trip|
        shipments_of(trip.employee).reverse.find { |shipment| same_haul?(trip.destination_state, trip.started_on, shipment) }
      end
    end

    def trips_by_employee_id
      @trips_by_employee_id ||= trips.select(&:employee).index_by { |trip| trip.employee.id }
    end

    def same_haul?(destination_state, started_on, shipment)
      shipment.destination_state == destination_state &&
        shipment.loading_on.between?(started_on - DAYS_LOADED_BEFORE_TRIP, started_on + DAYS_LOADED_AFTER_TRIP)
    end

    def loaded_after?(manifest, shipment)
      shipment.loading_on > manifest.trip_on && !same_haul?(manifest.final_destination&.last, manifest.trip_on, shipment)
    end

    def shipments
      @shipments ||= forwarded_to_fleet.where(loading_on: earliest_loading_on..)
        .preload(:employee).order(:loading_on, :id).to_a
    end

    def forwarded_to_fleet
      tenant.cargo_shipments.not_canceled.where.not(employee_id: nil).where.not(employee_id: tenant.employees.third_party_drivers.select(:id))
    end

    def earliest_loading_on
      ongoing = forwarded_to_fleet.where(delivery_on: date..).minimum(:loading_on)

      [ongoing, trips.map(&:started_on).min, date].compact.min - DAYS_LOADED_BEFORE_TRIP
    end

    def shipments_of(employee)
      return [] if employee.nil?

      @shipments_by_employee ||= shipments.group_by(&:employee_id)
      @shipments_by_employee.fetch(employee.id, [])
    end
  end
end
