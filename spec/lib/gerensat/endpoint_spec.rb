require 'rails_helper'

describe Gerensat::Endpoint do
  describe '.grouped' do
    it 'lists the 34 endpoints in the 8 groups, in order' do
      grouped = described_class.grouped

      expect(grouped.keys).to eq(%i[vehicles drivers brands vehicle_models temperature_ranges events trips positions])
      expect(grouped.transform_values(&:size)).to eq(
        vehicles: 5, drivers: 4, brands: 4, vehicle_models: 5, temperature_ranges: 5, events: 2, trips: 6, positions: 3,
      )
    end
  end

  describe '.authentication' do
    it 'returns the login endpoint' do
      expect(described_class.authentication).to have_attributes(key: :login, path: '/usuario/login', group: :authentication)
    end
  end

  describe '.all' do
    it 'documents every path of the client and nothing else' do
      client_paths = Gerensat::Client.constants.grep(/_PATH\z/).map { |name| Gerensat::Client.const_get(name) }

      expect(described_class.all.map(&:base_path)).to match_array(client_paths)
    end

    it 'has unique keys' do
      keys = described_class.all.map(&:key)

      expect(keys).to eq(keys.uniq)
    end

    it 'translates the description of every endpoint and the name of every group' do
      expect(described_class.all.map { |endpoint| I18n.exists?("gerensat_docs.endpoints.#{endpoint.key}") }).to all(be(true))
      expect(described_class.all.map { |endpoint| I18n.exists?("gerensat_docs.groups.#{endpoint.group}") }).to all(be(true))
    end

    it 'translates the type and the location of every parameter' do
      parameters = described_class.all.flat_map(&:parameters)

      expect(parameters.map { |parameter| I18n.exists?("gerensat_docs.types.#{parameter.type}") }).to all(be(true))
      expect(parameters.map(&:location).uniq).to match_array(%i[path body])
    end

    it 'declares every path placeholder as a path parameter' do
      endpoints = described_class.all
      placeholders = endpoints.to_h { |endpoint| [endpoint.key, endpoint.path.scan(/\{([^}]+)\}/).flatten] }
      path_parameters = endpoints.to_h do |endpoint|
        [endpoint.key, endpoint.parameters.select { |parameter| parameter.location == :path }.map(&:name)]
      end

      expect(path_parameters).to eq(placeholders)
    end
  end

  describe '#executable?' do
    it 'is true for a query endpoint' do
      expect(described_class.find(:position_history)).to be_executable
    end

    it 'is false for a write endpoint and for the login' do
      expect(described_class.find(:create_monitoring_request)).not_to be_executable
      expect(described_class.authentication).not_to be_executable
    end
  end

  describe '.find' do
    it 'finds an endpoint by its key' do
      expect(described_class.find('vehicle').path).to eq('/veiculo/obter/{cod_veiculo}')
    end
  end

  describe '#base_path' do
    it 'removes the path parameters' do
      expect(described_class.find(:events).base_path).to eq('/eventos/listar')
      expect(described_class.find(:vehicles).base_path).to eq('/veiculo/listar')
    end
  end

  describe '#request_example and #response_example' do
    it 'renders the examples as pretty JSON' do
      endpoint = described_class.find(:vehicle_events)

      expect(JSON.parse(endpoint.request_example)).to eq('cod_veiculo' => 1520, 'di' => '2026-12-01', 'df' => '2026-12-10')
      expect(endpoint.response_example).to start_with("{\n  \"status\": true,")
    end
  end

  describe '#description' do
    it 'reads the description from the locale' do
      expect(described_class.find(:brands).description).to eq('Lista as marcas de veículo, com a quantidade de modelos de cada uma.')
    end
  end

  describe '#dom_id' do
    it 'builds an HTML id from the key' do
      expect(described_class.find(:last_position).dom_id).to eq('gerensat-endpoint-last-position')
    end
  end

  describe Gerensat::Endpoint::Parameter do
    it 'tells whether the parameter is required' do
      expect(described_class.new(name: 'placa', location: :body, type: :string, required: true)).to be_required
      expect(described_class.new(name: 'obs', location: :body, type: :string, required: false)).not_to be_required
    end
  end
end
