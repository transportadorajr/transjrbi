module Gerensat
  class SyncPositionsCommand
    class << self
      def call(client: nil)
        new(client:).call
      end
    end

    def initialize(client: nil)
      @client = client
    end

    def call
      return 0 unless Gerensat.configured?

      positions = attributes_by_plate
      return 0 if positions.empty?

      synced_at = Time.current
      Tenant.find_each.sum { |tenant| sync(tenant, positions, synced_at) }
    end

    private

    attr_reader :client

    def attributes_by_plate
      (client || Client.new).last_positions(with_trip: true).each_with_object({}) do |position, attributes|
        plate = Atua::TransportDocument.normalize_plate(position.plate)
        next if plate.blank?

        attributes[plate] = attributes_for(position, plate)
      end
    end

    def sync(tenant, positions, synced_at)
      plates = tenant.atua_vehicles.where(plate: positions.keys).distinct.pluck(:plate)
      return 0 if plates.empty?

      rows = plates.map { |plate| positions.fetch(plate).merge(tenant_id: tenant.id, synced_at:) }
      VehiclePosition.upsert_all(rows, unique_by: %i[tenant_id plate])
      Rails.error.handle(severity: :error, context: { tenant_id: tenant.id }) { VehicleStops::RecordCommand.call(tenant) }
      rows.size
    end

    def attributes_for(position, plate)
      progress = position.trip&.progress

      {
        plate:, gerensat_vehicle_code: position.vehicle_code, recorded_at: position.recorded_at, latitude: position.latitude,
        longitude: position.longitude, speed: position.speed, ignition: position.ignition.presence, movement_status: position.status.presence,
        address: position.position.presence, reference: position.reference.presence, gerensat_driver_code: position.driver&.code,
        driver_name: position.driver&.name.presence, gerensat_trip_code: position.trip&.code, estimated_arrival_at: progress&.estimated_arrival_at,
        logistic_status: progress&.logistic_status, remaining_distance_meters: progress&.remaining_distance_meters
      }
    end
  end
end
