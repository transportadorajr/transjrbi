require 'rails_helper'

describe Gerensat::SyncPositionsCommand do
  let(:client) { instance_double(Gerensat::Client) }
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let(:positions) do
    Gerensat::Position.wrap_many(
      [
        {
          'cod_veiculo' => 1520, 'placa' => 'RHJ-4E07', 'datahora' => '2026-12-14 09:40:00', 'lat' => -23.55, 'lng' => -51.82, 'velocidade' => 72,
          'ignicao' => 'Ligada', 'status' => 'Em movimento', 'posicao' => 'BR-376, km 180, Mandaguari - PR', 'referencia' => '3 km de Mandaguari',
          'motorista' => { 'id' => 870, 'nome' => 'JOSÉ DA SILVA' },
          'viagem' => {
            'id' => 662_019,
            'transittime' => { 'chegadaEstimada' => '2026-12-14 18:30:00', 'statusLogistico' => 'No prazo', 'distanciaRestanteMetros' => 320_400 },
          }
        },
        { 'cod_veiculo' => 1521, 'placa' => 'ABC1D23', 'datahora' => '2026-12-14 09:41:00', 'posicao' => '' },
        { 'cod_veiculo' => 1522, 'placa' => 'ZZZ9Z99', 'datahora' => '2026-12-14 09:42:00' },
        { 'placa' => nil, 'datahora' => '2026-12-14 09:43:00' },
      ],
    )
  end

  around { |example| travel_to(Time.zone.local(2026, 12, 14, 9, 45)) { example.run } }

  before do
    create(:atua_vehicle, tenant:, plate: 'RHJ4E07')
    create(:atua_vehicle, tenant:, plate: 'ABC1D23')
    create(:atua_vehicle, tenant: other_tenant, plate: 'ABC1D23')
  end

  context 'with the Gerensat credentials configured' do
    before do
      allow(Gerensat).to receive(:configured?).and_return(true)
      allow(client).to receive(:last_positions).with(with_trip: true).and_return(positions)
    end

    it 'stores the last position of each vehicle in the fleet of each tenant' do
      expect { described_class.call(client:) }.to change(VehiclePosition, :count).by(3)

      expect(tenant.vehicle_positions.order(:plate).pluck(:plate)).to eq(%w[ABC1D23 RHJ4E07])
      expect(other_tenant.vehicle_positions.pluck(:plate)).to eq(%w[ABC1D23])
      expect(tenant.vehicle_positions.find_by!(plate: 'RHJ4E07')).to have_attributes(
        gerensat_vehicle_code: 1520, recorded_at: Time.zone.local(2026, 12, 14, 9, 40), latitude: -23.55, longitude: -51.82, speed: 72,
        ignition: 'Ligada', movement_status: 'Em movimento', address: 'BR-376, km 180, Mandaguari - PR', reference: '3 km de Mandaguari',
        gerensat_driver_code: 870, driver_name: 'JOSÉ DA SILVA', gerensat_trip_code: 662_019,
        estimated_arrival_at: Time.zone.local(2026, 12, 14, 18, 30), logistic_status: 'No prazo', remaining_distance_meters: 320_400,
        synced_at: Time.current
      )
      expect(tenant.vehicle_positions.find_by!(plate: 'ABC1D23')).to have_attributes(address: nil, estimated_arrival_at: nil)
    end

    it 'records the stops of the trucks' do
      expect { described_class.call(client:) }.to change { tenant.vehicle_stops.pluck(:plate) }.from([]).to(%w[RHJ4E07])
    end

    it 'keeps the positions when the stops fail' do
      allow(VehicleStops::RecordCommand).to receive(:call).and_raise(ActiveRecord::StatementInvalid)

      expect { described_class.call(client:) }.to change(VehiclePosition, :count).by(3)
    end

    it 'updates the stored position on the next sync instead of duplicating it' do
      create(:vehicle_position, tenant:, plate: 'RHJ4E07', address: 'BR-369, Ibiporã - PR', estimated_arrival_at: 1.day.ago,
                                synced_at: 15.minutes.ago)

      expect { described_class.call(client:) }.to change(VehiclePosition, :count).by(2)

      expect(tenant.vehicle_positions.find_by!(plate: 'RHJ4E07'))
        .to have_attributes(address: 'BR-376, km 180, Mandaguari - PR', estimated_arrival_at: Time.zone.local(2026, 12, 14, 18, 30),
                            synced_at: Time.current)
    end

    it 'keeps the last known position of a vehicle the API no longer lists' do
      kept = create(:vehicle_position, tenant:, plate: 'QWE1R23', address: 'Pátio de Maringá - PR')

      described_class.call(client:)

      expect(kept.reload.address).to eq('Pátio de Maringá - PR')
    end

    it 'raises the API error' do
      allow(client).to receive(:last_positions).and_raise(Gerensat::RequestError.new('Gerensat indisponível', status: 503))

      expect { described_class.call(client:) }.to raise_error(Gerensat::RequestError)
      expect(VehiclePosition.count).to eq(0)
    end
  end

  context 'without the Gerensat credentials' do
    before { allow(Gerensat).to receive(:configured?).and_return(false) }

    it 'stores nothing and does not call the API' do
      allow(client).to receive(:last_positions)

      expect(described_class.call(client:)).to eq(0)
      expect(client).not_to have_received(:last_positions)
      expect(VehiclePosition.count).to eq(0)
    end
  end
end
