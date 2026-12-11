require 'rails_helper'

describe Gerensat::ExecuteEndpointCommand do
  let(:client) { instance_double(Gerensat::Client) }
  let(:write_keys) do
    %i[
      create_vehicle update_vehicle create_driver update_driver create_brand update_brand create_vehicle_model update_vehicle_model
      create_temperature_range update_temperature_range update_trip_temperature_range create_monitoring_request
    ]
  end

  def endpoint(key)
    Gerensat::Endpoint.find(key)
  end

  describe '.call' do
    it 'returns the list returned by the API as formatted JSON' do
      vehicles = Gerensat::Vehicle.wrap_many([{ 'cod_veiculo' => 1520, 'placa' => 'ABC1D23', 'campo_novo' => 'x' }])
      allow(client).to receive(:vehicles).and_return(vehicles)

      json = described_class.call(endpoint(:vehicles), {}, client:)

      expect(JSON.parse(json)).to eq([{ 'cod_veiculo' => 1520, 'placa' => 'ABC1D23', 'campo_novo' => 'x' }])
      expect(json).to include("\n  {\n")
    end

    it 'passes the path parameter to the client' do
      allow(client).to receive(:vehicle).with(1520).and_return(Gerensat::Vehicle.cast('cod_veiculo' => 1520))

      json = described_class.call(endpoint(:vehicle), { cod_veiculo: 1520 }, client:)

      expect(JSON.parse(json)).to eq('cod_veiculo' => 1520)
    end

    it 'passes the period of the position history' do
      from = Date.new(2026, 12, 1)
      to = Date.new(2026, 12, 10)
      allow(client).to receive(:position_history).with(1520, from:, to:).and_return([])

      json = described_class.call(endpoint(:position_history), { cod_veiculo: 1520, di: from, df: to }, client:)

      expect(JSON.parse(json)).to eq([])
    end

    it 'passes the trip flag of the last positions' do
      allow(client).to receive(:last_positions).with(with_trip: true).and_return([])

      described_class.call(endpoint(:last_positions), { statusViagem: true }, client:)

      expect(client).to have_received(:last_positions).with(with_trip: true)
    end

    it 'shows null when the API returns no record' do
      allow(client).to receive(:last_position).with(1520, with_trip: false).and_return(nil)

      expect(described_class.call(endpoint(:last_position), { cod_veiculo: 1520, statusViagem: false }, client:)).to eq('null')
    end

    it 'refuses a write endpoint without calling the client' do
      expect { described_class.call(endpoint(:create_vehicle), {}, client:) }
        .to raise_error(described_class::NotExecutableError)
    end

    it 'refuses the login endpoint' do
      expect { described_class.call(endpoint(:login), {}, client:) }.to raise_error(described_class::NotExecutableError)
    end
  end

  describe '.executable?' do
    it 'allows every query endpoint of the catalog and nothing else' do
      query_keys = Gerensat::Endpoint.all.map(&:key) - write_keys - %i[login]

      expect(described_class::QUERIES.keys).to match_array(query_keys)
      expect(write_keys.map { |key| described_class.executable?(key) }).to all(be(false))
    end
  end
end
