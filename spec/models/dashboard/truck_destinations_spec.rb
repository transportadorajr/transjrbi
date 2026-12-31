require 'rails_helper'

RSpec.describe Dashboard::TruckDestinations do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:rio) { create(:macro_region, tenant:, name: 'RIO CAPITAL', state: 'RJ', city_names: ['Rio de Janeiro']) }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:ls) { create(:truck_group, :ls, tenant:) }
  let!(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let!(:carioca) { create_driver('CARIOCA', 501) }
  let(:destinations) { described_class.new(tenant:, period: Date.new(2026, 12, 14)..Date.new(2026, 12, 20)) }

  def create_driver(name, code)
    create(:employee, tenant:, name:, legal_id: nil, job_position: position, driver: create(:driver, tenant:, code:))
  end

  def create_shipment(**attributes)
    create(:cargo_shipment, tenant:, origin_city: maringa, destination_city: 'Rio de Janeiro', destination_state: 'RJ', **attributes)
  end

  context 'when five trucks of one group go to the same region' do
    let!(:drivers) { Array.new(5) { |index| create_driver("MOTORISTA #{index}", 600 + index) } }
    let!(:known_axles) { drivers.each_index { |index| create(:atua_transport_document, tenant:, plate: "BBB1B0#{index}", axles: 9) } }
    let!(:shipments) do
      drivers.each_with_index.map do |employee, index|
        create_shipment(employee:, plate: "BBB1B0#{index}", delivery_on: Date.new(2026, 12, index < 3 ? 16 : 17))
      end
    end
    let!(:to_parana) { create_shipment(employee: carioca, destination_city: 'Maringá', destination_state: 'PR', delivery_on: Date.new(2026, 12, 15)) }
    let!(:open_from_rio) { create_shipment(origin_city: tenant.cities.find_by!(name: 'Rio de Janeiro'), loading_on: Date.new(2026, 12, 17)) }

    it 'groups them by region, truck group and day, with the open shipments that leave it' do
      region = destinations.regions.first

      expect(destinations.regions.map { |item| [item.macro_region, item.rows.size] }).to eq([[rio, 5], [north, 1]])
      expect(region.truck_groups).to eq([[rodotrem, 5]])
      expect(region.days).to eq([[Date.new(2026, 12, 16), 3], [Date.new(2026, 12, 17), 2]])
      expect(region.without_return_count).to eq(5)
      expect(region.open_shipments_count).to eq(1)
      expect(destinations.regions.last.truck_groups).to eq([[nil, 1]])
    end

    it 'keeps only the chosen truck group and period' do
      only_ls = described_class.new(tenant:, period: destinations.period, truck_group_id: ls.id)
      last_day = described_class.new(tenant:, period: Date.new(2026, 12, 17)..Date.new(2026, 12, 20))

      expect(only_ls.regions).to eq([])
      expect(last_day.rows.map(&:shipment)).to eq(shipments.last(2))
    end
  end

  context 'when the driver is already on the trip of the shipment' do
    let!(:finished) { create_shipment(employee: carioca, loading_on: Date.new(2026, 12, 9), destination_state: 'SP', delivery_on: Date.new(2026, 12, 14)) }
    let!(:current) { create_shipment(employee: carioca, loading_on: Date.new(2026, 12, 12), delivery_on: Date.new(2026, 12, 15)) }
    let!(:trip) { create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13)) }

    it 'counts the truck once, with the delivery date of the shipment' do
      expect(destinations.rows.map { |row| [row.shipment, row.plate, row.arrival_on, row.late?] })
        .to eq([[current, trip.plate, Date.new(2026, 12, 15), false]])
      expect(destinations.undated_rows).to eq([])
    end

    context 'with the truck tracked' do
      let!(:tracked) { create(:vehicle_position, tenant:, plate: trip.plate, estimated_arrival_at: Time.zone.local(2026, 12, 16, 18)) }

      it 'uses the tracked arrival when it is later than the delivery date' do
        expect(destinations.rows.sole).to have_attributes(expected_on: Date.new(2026, 12, 16), arrival_at: tracked.estimated_arrival_at)
      end

      it 'ignores a tracked arrival earlier than the delivery date' do
        tracked.update!(estimated_arrival_at: Time.zone.local(2026, 12, 14, 18))

        expect(destinations.rows.sole).to have_attributes(expected_on: Date.new(2026, 12, 15), arrival_at: nil)
      end
    end

    it 'shows today a delivery that is late' do
      current.update!(delivery_on: Date.new(2026, 12, 13))

      expect(destinations.rows.sole).to have_attributes(expected_on: Date.new(2026, 12, 13), arrival_on: Date.new(2026, 12, 14), late?: true)
    end

    it 'has no return while the driver has no other shipment' do
      expect(destinations.rows.sole.return_shipment).to be_nil
    end

    context 'with a next shipment of the driver' do
      let!(:back) do
        create_shipment(employee: carioca, loading_on: Date.new(2026, 12, 15), destination_city: 'Maringá', destination_state: 'PR',
                        delivery_on: Date.new(2026, 12, 17))
      end

      it 'links it as the return' do
        expect(destinations.rows.map { |row| [row.shipment, row.return_shipment] }).to eq([[current, back], [back, nil]])
      end
    end
  end

  context 'when there is no date or no known region' do
    let!(:pato) { create_driver('PATO', 502) }
    let!(:gilson) { create_driver('GILSON', 503) }
    let!(:trip) { create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13)) }
    let!(:only_state) { create_shipment(employee: pato, destination_city: nil, delivery_on: Date.new(2026, 12, 16)) }
    let!(:uncovered) { create_shipment(employee: gilson, destination_city: 'Niterói', delivery_on: Date.new(2026, 12, 16)) }

    it 'keeps every truck in sight' do
      expect(destinations.undated_rows.map(&:employee)).to eq([carioca])
      expect(destinations.regions.map { |region| [region.key, region.rows.size, region.undated_count, region.open_shipments_count] })
        .to contain_exactly(['RJ-unknown', 1, 0, 0], ['RJ-uncovered', 1, 0, 0], [rio.id.to_s, 0, 1, 0])
    end
  end

  context 'with trucks that must not be counted' do
    let!(:third_party) { create_shipment(forwarding_note: 'AMARAL', delivery_on: Date.new(2026, 12, 16)) }
    let!(:third_party_driver) do
      create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'third_party_driver'))
    end
    let!(:third_party_shipment) { create_shipment(employee: third_party_driver, plate: 'TER1A11', delivery_on: Date.new(2026, 12, 16)) }
    let!(:canceled) { create_shipment(employee: carioca, canceled_at: Time.current, delivery_on: Date.new(2026, 12, 16)) }
    let!(:delivered) { create_shipment(employee: carioca, loading_on: Date.new(2026, 12, 10), delivery_on: Date.new(2026, 12, 13)) }
    let!(:other_tenant) { create(:tenant) }
    let!(:stranger) do
      create(:cargo_shipment, tenant: other_tenant, employee: create(:employee, tenant: other_tenant), delivery_on: Date.new(2026, 12, 16))
    end
    let!(:third_party_trip) { create_fleet_trip(tenant, 777, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13)) }

    it 'ignores third parties, canceled and delivered shipments and other tenants' do
      expect(destinations.regions).to eq([])
    end

    context 'when the truck of the trip is of the own fleet' do
      let!(:vehicle) do
        create(:atua_vehicle, tenant:, plate: third_party_trip.plate, ownership: Atua::Vehicle::OWN_OWNERSHIP, category: Atua::Vehicle::TRACTOR_CATEGORY)
      end

      it 'keeps the trip even without an employee for the driver' do
        expect(destinations.undated_rows.map(&:plate)).to eq([vehicle.plate])
      end
    end
  end

  context 'when the destinations of the trips have no state' do
    let!(:pato) { create_driver('PATO', 502) }
    let!(:without_state) { create_fleet_trip(tenant, 501, city: 'Exterior', state: nil, started_on: Date.new(2026, 12, 13)) }
    let!(:with_state) { create_fleet_trip(tenant, 502, city: 'Niterói', state: 'RJ', started_on: Date.new(2026, 12, 13)) }

    it 'still orders the regions' do
      expect(destinations.regions.map(&:key)).to eq(%w[-uncovered RJ-uncovered])
    end
  end

  describe '.sorted' do
    let!(:elcio) { create_driver('ÉLCIO', 502) }
    let!(:shipments) do
      [create_shipment(employee: elcio, delivery_on: Date.new(2026, 12, 15)), create_shipment(employee: carioca, delivery_on: Date.new(2026, 12, 16))]
    end

    it 'sorts by the driver or the arrival and keeps the order for an unknown column' do
      names = ->(column, direction) { described_class.sorted(destinations.rows, column, direction).map(&:driver_name) }

      expect(names.call('driver', 'asc')).to eq(%w[CARIOCA ÉLCIO])
      expect(names.call('arrival', 'desc')).to eq(%w[CARIOCA ÉLCIO])
      expect(names.call('other', 'asc')).to eq(%w[ÉLCIO CARIOCA])
    end
  end
end
