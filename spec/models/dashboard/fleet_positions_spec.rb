require 'rails_helper'

RSpec.describe Dashboard::FleetPositions do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:job_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:rio) { create(:macro_region, tenant:, name: 'RIO CAPITAL', state: 'RJ', city_names: ['Rio de Janeiro']) }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let!(:carioca) { create_driver('CARIOCA', 501) }
  let(:rows) { described_class.new(tenant:).rows }

  def create_driver(name, code)
    create(:employee, tenant:, name:, legal_id: nil, job_position:, driver: create(:driver, tenant:, code:))
  end

  def create_shipment(**attributes)
    create(:cargo_shipment, tenant:, origin_city: maringa, **attributes)
  end

  def create_closed_trip(code, plate:, started_on:)
    create_fleet_trip(tenant, code, city: 'Maringá', state: 'PR', started_on:, plate:).tap { |trip| trip.update!(closed_at: Time.zone.local(2026, 12, 13, 18)) }
  end

  context 'when the truck is on a trip' do
    let!(:trip) { create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12)) }
    let!(:position) do
      create(:vehicle_position, tenant:, plate: trip.plate, address: 'BR-376, MARING - PR', estimated_arrival_at: Time.zone.local(2026, 12, 16, 18))
    end

    it 'shows the driver, the position, the destination and that there is no next shipment' do
      expect(rows.sole).to have_attributes(
        plate: trip.plate, driver_name: 'CARIOCA', employee: carioca, truck_group: rodotrem, position:, position_city: 'Maringá', macro_region: rio,
        situation: :on_trip, destination_city: 'Rio de Janeiro', destination_state: 'RJ', expected_on: Date.new(2026, 12, 16),
        arrival_at: position.estimated_arrival_at, late: false, next_shipment: nil, maintenance: false, forwardable: true
      )
    end

    it 'does not take the shipment being carried as the next one' do
      create_shipment(employee: carioca, plate: trip.plate, destination_state: 'RJ', loading_on: Date.new(2026, 12, 11), delivery_on: Date.new(2026, 12, 13))
      position.update!(estimated_arrival_at: nil)

      expect(rows.sole).to have_attributes(next_shipment: nil, expected_on: Date.new(2026, 12, 13), late: true)
    end

    it 'shows the shipment to load after the arrival' do
      shipment = create_shipment(employee: carioca, plate: trip.plate, loading_on: Date.new(2026, 12, 17))

      expect(rows.sole).to have_attributes(next_shipment: shipment, forwardable: false)
    end

    it 'shows a shipment forwarded with the loading before the expected arrival' do
      shipment = create_shipment(employee: carioca, plate: trip.plate, loading_on: Date.new(2026, 12, 15))

      expect(rows.sole.next_shipment).to eq(shipment)
    end

    context 'when a shipment is forwarded to a third party driver' do
      let!(:third_party) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'third_party_driver')) }
      let!(:truck) { create(:atua_vehicle, tenant:, plate: 'PAR1A11', ownership: Atua::Vehicle::OWN_OWNERSHIP, category: Atua::Vehicle::TRACTOR_CATEGORY) }
      let!(:position) { create(:vehicle_position, tenant:, plate: 'PAR1A11') }
      let!(:shipment) { create_shipment(employee: third_party, plate: 'PAR1A11', loading_on: Date.new(2026, 12, 17)) }

      it 'does not take it as the next shipment of the truck' do
        expect(rows.map { |row| [row.plate, row.next_shipment] }).to contain_exactly([trip.plate, nil], ['PAR1A11', nil])
      end
    end

    it 'keeps the truck without a tracker' do
      position.destroy!

      expect(rows.sole).to have_attributes(plate: trip.plate, position: nil, situation: :on_trip)
    end

    it 'ignores a canceled shipment' do
      create_shipment(employee: carioca, plate: trip.plate, loading_on: Date.new(2026, 12, 17), canceled: true)

      expect(rows.sole.next_shipment).to be_nil
    end
  end

  context 'when the truck has no trip' do
    let!(:truck) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }
    let!(:position) { create(:vehicle_position, tenant:, plate: 'RHJ4E07', address: 'Rua A, MARING - PR') }
    let!(:last_trip) { create_closed_trip(501, plate: 'RHJ4E07', started_on: Date.new(2026, 12, 10)) }

    it 'takes the driver of the last trip and the region of the position' do
      expect(rows.sole).to have_attributes(driver_name: 'CARIOCA', employee: carioca, macro_region: north, situation: :away, truck_group: nil,
                                           expected_on: nil, next_shipment: nil, forwardable: true)
    end

    it 'tells the truck that is at the base' do
      position.update!(reference: 'em Base Transportadora Jr, Cascavel, Pr')

      expect(rows.sole.situation).to eq(:at_base)
    end

    it 'shows the shipment forwarded to the plate, with its driver' do
      other = create_driver('PATO', 502)
      shipment = create_shipment(employee: other, plate: 'RHJ4E07', loading_on: Date.new(2026, 12, 15))

      expect(rows.sole).to have_attributes(next_shipment: shipment, driver_name: 'PATO', forwardable: false)
    end

    it 'does not take the shipment of the finished trip as the next one' do
      create_shipment(employee: carioca, plate: 'RHJ4E07', destination_state: 'PR', loading_on: Date.new(2026, 12, 11), delivery_on: Date.new(2026, 12, 14))

      expect(rows.sole.next_shipment).to be_nil
    end

    it 'does not offer the truck of a driver on a day off' do
      create(:work_schedule_day, tenant:, employee: carioca, date: Date.current, kind_type: 'day_off')

      expect(rows.sole.forwardable).to be(false)
    end

    it 'leaves the truck without a driver when the driver left with another truck' do
      last_trip.update!(closed_at: nil)
      create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13), plate: 'BBB1B01')

      expect(rows.to_h { |row| [row.plate, [row.driver_name, row.situation]] }).to eq('RHJ4E07' => [nil, :away], 'BBB1B01' => ['CARIOCA', :on_trip])
    end

    it 'marks the truck with an open maintenance order' do
      create(:maintenance_order, tenant:, plate: 'RHJ4E07')

      expect(rows.sole.maintenance).to be(true)
    end
  end

  context 'with vehicles that are not trucks of the fleet' do
    let!(:third_party) { create(:atua_vehicle, tenant:, plate: 'TER1A11', ownership: 'Terceiro') }
    let!(:other_tenant) { create(:tenant) }
    let!(:other_truck) { create(:atua_vehicle, tenant: other_tenant, plate: 'OUT1A11') }

    before do
      create(:vehicle_position, tenant:, plate: 'TER1A11')
      create(:vehicle_position, tenant: other_tenant, plate: 'OUT1A11')
    end

    it 'leaves out third parties and the trucks of another tenant' do
      expect(rows).to eq([])
      expect(described_class.new(tenant: other_tenant).rows.map(&:plate)).to eq(%w[OUT1A11])
    end
  end

  context 'with trucks in every situation' do
    let!(:pato) { create_driver('PATO', 502) }
    let!(:zeca) { create_driver('ZECA', 503) }
    let!(:truck) { create(:atua_vehicle, tenant:, plate: 'PAR1A11') }

    before do
      create(:vehicle_position, tenant:, plate: 'PAR1A11')
      [501, 502, 503].each { |code| create_fleet_trip(tenant, code, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12)) }
      create(:vehicle_position, tenant:, plate: 'AAA1A03', estimated_arrival_at: Time.zone.local(2026, 12, 15, 8))
      create_shipment(employee: carioca, plate: 'AAA1A01', loading_on: Date.new(2026, 12, 18))
    end

    it 'puts first the trucks without a shipment, from the free one to the last to arrive' do
      expect(rows.map(&:plate)).to eq(%w[PAR1A11 AAA1A03 AAA1A02 AAA1A01])
    end

    it 'counts each situation' do
      expect(described_class.counts(rows)).to eq(total: 4, without_shipment: 3, with_shipment: 1, on_trip: 3, at_base: 0, away: 1)
    end

    it 'sorts by driver and arrival, leaving the blank ones at the end' do
      expect(described_class.sorted(rows, 'driver', 'desc').map(&:driver_name)).to eq(['ZECA', 'PATO', 'CARIOCA', nil])
      expect(described_class.sorted(rows, 'arrival', 'desc').first.plate).to eq('AAA1A03')
      expect(described_class.sorted(rows, 'plate', 'asc')).to eq(rows)
    end
  end
end
