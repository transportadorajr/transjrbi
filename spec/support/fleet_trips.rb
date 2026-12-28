module FleetTripsHelper
  def create_fleet_trip(tenant, driver_code, city:, state:, started_on:, axles: 9, driver_name: nil, plate: "AAA1A#{driver_code.to_s.last(2)}")
    manifest = create(:atua_manifest, tenant:, plate:, trip_started_at: started_on.in_time_zone + 8.hours, closed_at: nil)
    document = create(:atua_transport_document, tenant:, driver_code:, driver_name:, axles:)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                    origin_city: 'Ipatinga', origin_state: 'MG', destination_city: city, destination_state: state)
    manifest
  end
end

RSpec.configure do |config|
  config.include FleetTripsHelper
end
