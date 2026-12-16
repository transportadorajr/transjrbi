require 'rails_helper'

describe Gerensat::TripEstimatesCommand do
  let(:client) { instance_double(Gerensat::Client) }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:positions) do
    Gerensat::Position.wrap_many(
      [
        {
          'placa' => 'RHJ-4E07', 'datahora' => '2026-12-14 09:40:00', 'posicao' => 'BR-376, km 180, Mandaguari - PR',
          'viagem' => {
            'id' => 662_019,
            'transittime' => { 'chegadaEstimada' => '2026-12-14 18:30:00', 'statusLogistico' => 'No prazo', 'distanciaRestanteMetros' => 320_400 },
          }
        },
        { 'placa' => 'ABC1D23', 'datahora' => '2026-12-14 09:41:00', 'posicao' => '' },
        { 'placa' => nil, 'datahora' => '2026-12-14 09:42:00' },
      ],
    )
  end

  before { allow(Rails).to receive(:cache).and_return(cache) }

  context 'with the Gerensat credentials configured' do
    before { allow(Gerensat).to receive(:configured?).and_return(true) }

    it 'returns the estimate of each plate of the trips with a monitoring request' do
      allow(client).to receive(:last_positions).with(with_trip: true).and_return(positions)

      estimates = described_class.call(client:)

      expect(estimates.keys).to eq(%w[RHJ4E07 ABC1D23])
      expect(estimates['RHJ4E07']).to have_attributes(
        plate: 'RHJ4E07', estimated_arrival_at: Time.zone.local(2026, 12, 14, 18, 30), logistic_status: 'No prazo',
        remaining_distance_meters: 320_400, remaining_km: 320, position: 'BR-376, km 180, Mandaguari - PR',
        recorded_at: Time.zone.local(2026, 12, 14, 9, 40)
      )
      expect(estimates['ABC1D23']).to have_attributes(estimated_arrival_at: nil, logistic_status: nil, remaining_km: nil, position: nil)
    end

    it 'reuses the cached estimates on the next calls' do
      allow(client).to receive(:last_positions).with(with_trip: true).and_return(positions)

      2.times { described_class.call(client:) }

      expect(client).to have_received(:last_positions).once
    end

    it 'returns no estimate and reports the error when the API fails' do
      error = Gerensat::RequestError.new('Gerensat indisponível', status: 503)
      allow(client).to receive(:last_positions).and_raise(error)
      allow(Rails.error).to receive(:report)

      expect(described_class.call(client:)).to eq({})
      expect(Rails.error).to have_received(:report).with(error)
    end
  end

  context 'without the Gerensat credentials' do
    before { allow(Gerensat).to receive(:configured?).and_return(false) }

    it 'does not call the API' do
      allow(client).to receive(:last_positions)

      expect(described_class.call(client:)).to eq({})
      expect(client).not_to have_received(:last_positions)
    end
  end
end
