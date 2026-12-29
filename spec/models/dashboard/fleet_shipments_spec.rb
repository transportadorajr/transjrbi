require 'rails_helper'

RSpec.describe Dashboard::FleetShipments do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:origin) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:carioca) { create(:employee, tenant:, name: 'CARIOCA', legal_id: nil, job_position: position, driver: create(:driver, tenant:, code: 501)) }
  let!(:manifest) { create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12)) }
  let!(:carried) { create_shipment(destination_state: 'RJ', loading_on: Date.new(2026, 12, 11), delivery_on: Date.new(2026, 12, 15)) }
  let!(:early) { create_shipment(loading_on: Date.new(2026, 12, 14)) }
  let!(:later) { create_shipment(loading_on: Date.new(2026, 12, 16)) }
  let(:trips) { Dashboard::FleetTrips.new(tenant:).all }
  let(:shipments) { described_class.new(tenant:, trips:) }

  def create_shipment(**attributes)
    create(:cargo_shipment, tenant:, origin_city: origin, employee: carioca, plate: 'AAA1A01', **attributes)
  end

  it 'separates the shipment on the truck from the next ones' do
    expect(shipments.carried_by(trips.sole)).to eq(carried)
    expect(shipments.expected_on(trips.sole, carried)).to eq(Date.new(2026, 12, 15))
    expect(shipments.upcoming).to eq([early, later])
  end

  it 'finds the shipment after the arrival, and the first one of the driver whatever the arrival' do
    arguments = { carried:, started_on: Date.new(2026, 12, 12) }

    expect(shipments.next_for(carioca, expected_on: Date.new(2026, 12, 15), **arguments)).to eq(later)
    expect(shipments.next_for(carioca, expected_on: nil, **arguments)).to eq(early)
    expect(shipments.next_for(nil, expected_on: nil, **arguments)).to be_nil
    expect(shipments.next_for_driver(carioca)).to eq(early)
    expect(shipments.next_for_driver(nil)).to be_nil
  end

  it 'finds the shipment of a plate that was not loaded in its last trip' do
    without_trips = described_class.new(tenant:, trips: [])

    expect(without_trips.next_for_truck('AAA1A01', last_trip: manifest)).to eq(early)
    expect(without_trips.next_for_truck('AAA1A01')).to eq(carried)
    expect(without_trips.next_for_truck('ZZZ1Z01')).to be_nil
  end

  it 'lists every shipment of a driver or a plate that was not loaded in the last trip' do
    without_trips = described_class.new(tenant:, trips: [])

    expect(shipments.upcoming_for_driver(carioca)).to eq([early, later])
    expect(shipments.upcoming_for_driver(nil)).to eq([])
    expect(without_trips.upcoming_for_driver(carioca)).to eq([carried, early, later])
    expect(without_trips.upcoming_for_driver(carioca, last_trip: manifest)).to eq([early, later])
    expect(without_trips.upcoming_for_truck('AAA1A01', last_trip: manifest)).to eq([early, later])
    expect(without_trips.upcoming_for_truck('ZZZ1Z01')).to eq([])
  end
end
