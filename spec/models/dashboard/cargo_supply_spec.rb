require 'rails_helper'

RSpec.describe Dashboard::CargoSupply do
  let!(:tenant) { create(:tenant) }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:northwest) { create(:macro_region, tenant:, name: 'NOROESTE DO PARANÁ', state: 'PR', city_names: ['Paranavaí']) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:ls) { create(:truck_group, :ls, tenant:) }
  let(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let(:paranavai) { tenant.cities.find_by!(name: 'Paranavaí') }

  around { |example| travel_to(Time.zone.local(2026, 12, 14, 10)) { example.run } }

  before do
    maringa.update!(base: true)
  end

  def create_driver(name, code, **attributes)
    create(:employee, tenant:, name:, legal_id: nil, job_position: driver_position, driver: create(:driver, tenant:, code:), **attributes)
  end

  def create_trip(driver_code, destination_city:, destination_state: 'PR', axles: 9, closed_at: nil, driver_name: nil)
    manifest = create(:atua_manifest, tenant:, plate: "AAA#{driver_code}", trip_started_at: Time.zone.local(2026, 12, 12, 8), closed_at:)
    document = create(:atua_transport_document, tenant:, driver_code:, driver_name:, axles:)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                    origin_city: 'Ipatinga', origin_state: 'MG', destination_city:, destination_state:)
    manifest
  end

  context 'with trips arriving in the regions and drivers at the base' do
    let!(:carioca) { create_driver('JOSÉ DA SILVA', 501, nickname: 'CARIOCA') }
    let!(:pato) { create_driver('PEDRO SOUZA', 502, nickname: 'PATO') }
    let!(:gilson) { create_driver('GILSON GORDO', 503) }
    let!(:resting) { create_driver('BRUNO FOLGA', 504) }
    let!(:excluded) { create(:excluded_driver, tenant:, code: 888) }
    let!(:forwarded) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'RIO AZUL', loading_on: Date.new(2026, 12, 15), employee: carioca)
    end

    before do
      create_trip(501, destination_city: 'Maringá')
      create_trip(502, destination_city: 'Paranavaí', axles: 6)
      create_trip(777, destination_city: 'Maringá', driver_name: 'AMARAL BIGOLIN')
      create_trip(888, destination_city: 'Maringá')
      create_trip(503, destination_city: 'Maringá', closed_at: Time.zone.local(2026, 12, 13, 18))
      create(:work_schedule_day, employee: resting, date: Date.new(2026, 12, 14), city: maringa)
    end

    it 'lists the trucks arriving in the base region and the drivers available today' do
      supply = described_class.new(tenant:)

      expect(supply.region_ids).to eq([north.id])
      expect(supply.rows.map { |row| [row.kind, row.driver_name, row.plate, row.truck_group&.name, row.destination_city, row.macro_region&.name] })
        .to eq(
          [
            [:arriving, 'AMARAL BIGOLIN', 'AAA777', 'Rodotrem', 'Maringá', 'NORTE DO PARANÁ'],
            [:arriving, 'CARIOCA', 'AAA501', 'Rodotrem', 'Maringá', 'NORTE DO PARANÁ'],
            [:available, 'GILSON GORDO', nil, nil, nil, nil],
          ],
        )
      expect(supply.rows.map(&:shipment)).to eq([nil, forwarded, nil])
      expect(supply.rows.map(&:forwardable?)).to eq([false, false, true])
      expect(supply.to_allocate_count).to eq(2)
    end

    it 'lists the trucks arriving in the filtered region' do
      supply = described_class.new(tenant:, macro_region_id: northwest.id.to_s)

      arriving = supply.rows.select(&:arriving?)
      expect(arriving.map { |row| [row.driver_name, row.truck_group&.name, row.employee, row.trip_started_on] })
        .to eq([['PATO', '6 eixos', pato, Date.new(2026, 12, 12)]])
    end

    it 'finds the row of a driver' do
      expect(described_class.new(tenant:).row_for(gilson).kind).to eq(:available)
      expect(described_class.new(tenant:).row_for(resting)).to be_nil
    end
  end

  context 'with the Gerensat positions stored for the arriving trucks' do
    let!(:carioca) { create_driver('JOSÉ DA SILVA', 501, nickname: 'CARIOCA') }
    let!(:pato) { create_driver('PEDRO SOUZA', 502, nickname: 'PATO') }
    let!(:carioca_position) do
      create(:vehicle_position, tenant:, plate: 'AAA501', estimated_arrival_at: Time.zone.local(2026, 12, 15, 18), logistic_status: 'Atrasado',
                                remaining_distance_meters: 410_000, address: 'BR-376, Apucarana - PR')
    end
    let!(:pato_position) do
      create(:vehicle_position, tenant:, plate: 'AAA502', estimated_arrival_at: Time.zone.local(2026, 12, 14, 16), logistic_status: 'No prazo',
                                remaining_distance_meters: 95_000, address: 'PR-317, Floresta - PR')
    end

    before do
      create(:vehicle_position, plate: 'AAA777', estimated_arrival_at: Time.zone.local(2026, 12, 14, 12))
      create_trip(777, destination_city: 'Maringá', driver_name: 'AMARAL BIGOLIN')
      create_trip(501, destination_city: 'Maringá')
      create_trip(502, destination_city: 'Maringá')
    end

    it 'links the stored position of the tenant by the plate and lists the earliest arrival first' do
      rows = described_class.new(tenant:).rows.select(&:arriving?)

      expect(VehiclePosition.count).to eq(3)
      expect(rows.map { |row| [row.driver_name, row.estimated_arrival_at] }).to eq(
        [['PATO', Time.zone.local(2026, 12, 14, 16)], ['CARIOCA', Time.zone.local(2026, 12, 15, 18)], ['AMARAL BIGOLIN', nil]],
      )
      expect(rows.map(&:position)).to eq([pato_position, carioca_position, nil])
    end

    it 'restores the accents of the registered cities of the tenant' do
      create(:city, tenant:, name: 'Céu Azul', state: 'PR')
      create(:city, name: 'Catalão', state: 'GO')
      pato_position.update!(address: 'BR-277, CU AZUL - PR')
      carioca_position.update!(address: 'BR-050, CATALO - GO')

      rows = described_class.new(tenant:).rows.select(&:arriving?)

      expect(rows.map(&:position_city)).to eq(['Céu Azul', 'CATALO', nil])
    end

    it 'keeps the name of the tracker when two registered cities could match it' do
      create(:city, tenant:, name: 'Céu Azul', state: 'PR')
      create(:city, tenant:, name: 'Cêu Azul', state: 'PR')
      pato_position.update!(address: 'BR-277, CU AZUL - PR')

      expect(described_class.new(tenant:).rows.first.position_city).to eq('CU AZUL')
    end
  end

  describe '#compatible_shipments' do
    let!(:pato) { create_driver('PEDRO SOUZA', 502, nickname: 'PATO') }
    let!(:coamo) { create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'COAMO') }
    let!(:indemil) { create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'INDEMIL', loading_on: Date.new(2026, 12, 16)) }
    let!(:other_region) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA') }
    let!(:past) { create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'REGIO', loading_on: Date.new(2026, 12, 11)) }
    let!(:taken) { create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'ALAMEDA', forwarding_note: 'TERCEIRO') }

    before { create_trip(502, destination_city: 'Paranavaí', axles: 6) }

    it 'keeps the open shipments of the truck region' do
      supply = described_class.new(tenant:, macro_region_id: northwest.id.to_s)

      expect(supply.compatible_shipments(supply.row_for(pato))).to eq([coamo, indemil])
    end
  end
end
