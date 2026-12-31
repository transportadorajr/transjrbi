module Copilot
  class FindNextShipmentsCommand
    LIMIT = 5
    REPORT_TYPES = %i[transport_documents manifests].freeze

    class << self
      def call(contact, plate: nil)
        new(contact, plate:).call
      end
    end

    def initialize(contact, plate: nil)
      @contact = contact
      @plate = Atua::Vehicle.normalize_plate(plate).presence
    end

    def call
      return { status: :missing_filter, last_synced_at: } if contact.profile_administrative? && truck_plate.nil?

      {
        status: shipments.any? ? :ok : :not_found,
        last_synced_at:,
        shipments_count: shipments.size,
        shipments: shipments.first(LIMIT).map { |shipment| shipment_attributes(shipment) },
      }
    end

    private

    attr_reader :contact, :plate

    delegate :tenant, to: :contact

    def last_synced_at
      tenant.last_synced_at_of(REPORT_TYPES)
    end

    def truck_plate
      plate || contact.default_plate
    end

    def employee
      @employee ||= contact.effective_driver&.employee || contact.employee
    end

    def shipments
      @shipments ||= contact.profile_administrative? ? truck_shipments : driver_shipments
    end

    def truck_shipments
      open_trip = trips.any? { |trip| trip.employee && trip.plate == truck_plate }

      fleet_shipments.upcoming_for_truck(truck_plate, last_trip: (last_trip_of(manifests.where(plate: truck_plate)) unless open_trip))
    end

    def driver_shipments
      open_trip = trips.any? { |trip| trip.employee && trip.employee == employee }
      last_trip = last_trip_of(manifests.by_transport_documents(contact.transport_documents)) unless open_trip
      upcoming = fleet_shipments.upcoming_for_driver(employee, last_trip:)

      plate ? upcoming.select { |shipment| shipment.plate == plate } : upcoming
    end

    def manifests
      tenant.atua_manifests.trips
    end

    def last_trip_of(manifests)
      manifests.order(Arel.sql(Atua::Manifest.trip_on_sql).desc, code: :desc).first
    end

    def trips
      @trips ||= Dashboard::FleetTrips.new(tenant:).all
    end

    def fleet_shipments
      @fleet_shipments ||= Dashboard::FleetShipments.new(tenant:, trips:)
    end

    def shipment_attributes(shipment)
      {
        order_number: shipment.order_number,
        customer: shipment.customer_name,
        loading_on: shipment.loading_on,
        origin: place(shipment.origin_city.name, shipment.origin_city.state),
        destination: place(shipment.destination_city, shipment.destination_state),
        delivery_on: shipment.delivery_on,
        delivery_time: shipment.delivery_time,
        recipient: shipment.recipient_name,
        unloading_contact_name: shipment.unloading_contact_name,
        unloading_contact_phone: shipment.unloading_contact_phone,
        weight_tons: shipment.weight_tons,
        plate: shipment.plate,
        trailer_plate: shipment.trailer_plate,
        notes: shipment.notes,
      }
    end

    def place(city, state)
      [city, state].compact_blank.join('/')
    end
  end
end
