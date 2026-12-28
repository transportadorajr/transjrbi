require 'rails_helper'

RSpec.describe Dashboard::FleetTrips do
  around { |example| travel_to(Time.zone.local(2026, 12, 14, 9)) { example.run } }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let!(:position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:rio) { create(:macro_region, tenant:, name: 'RIO CAPITAL', state: 'RJ', city_names: ['Rio de Janeiro']) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:carioca) do
    create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', legal_id: nil, job_position: position, driver: create(:driver, tenant:, code: 501))
  end
  let!(:excluded) { create(:excluded_driver, tenant:, code: 888) }
  let!(:tracked) { create(:vehicle_position, tenant:, plate: 'AAA1A01') }

  before do
    create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13))
    create_fleet_trip(tenant, 777, city: 'Niterói', state: 'RJ', started_on: Date.new(2026, 12, 12), driver_name: 'AMARAL', axles: nil)
    create_fleet_trip(tenant, 888, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12))
    create_fleet_trip(other_tenant, 999, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12))
  end

  it 'reads the open trips of the tenant, without the excluded drivers' do
    trips = described_class.new(tenant:).all.sort_by(&:driver_code)

    expect(trips.map { |trip| [trip.driver_name, trip.employee, trip.truck_group, trip.destination_city, trip.macro_region, trip.started_on, trip.position] })
      .to eq([['CARIOCA', carioca, rodotrem, 'Rio de Janeiro', rio, Date.new(2026, 12, 13), tracked],
              ['AMARAL', nil, nil, 'Niterói', nil, Date.new(2026, 12, 12), nil]])
  end
end
