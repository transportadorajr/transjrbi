module Gerensat
  class ExecuteEndpointCommand
    class NotExecutableError < StandardError; end

    QUERIES = {
      vehicles: ->(client, _arguments) { client.vehicles },
      vehicle: ->(client, arguments) { client.vehicle(arguments[:cod_veiculo]) },
      vehicle_options: ->(client, _arguments) { client.vehicle_options },
      drivers: ->(client, _arguments) { client.drivers },
      driver_options: ->(client, _arguments) { client.driver_options },
      brands: ->(client, _arguments) { client.brands },
      brand_options: ->(client, _arguments) { client.brand_options },
      vehicle_models: ->(client, arguments) { client.vehicle_models(arguments[:cod_marca]) },
      vehicle_model: ->(client, arguments) { client.vehicle_model(arguments[:cod_modelo]) },
      vehicle_model_options: ->(client, arguments) { client.vehicle_model_options(arguments[:cod_marca]) },
      temperature_ranges: ->(client, _arguments) { client.temperature_ranges },
      temperature_range: ->(client, arguments) { client.temperature_range(arguments[:cod_faixa_temperatura]) },
      temperature_range_options: ->(client, _arguments) { client.temperature_range_options },
      events: ->(client, arguments) { client.events(after: arguments[:cod_evento]) },
      vehicle_events: ->(client, arguments) { client.vehicle_events(arguments[:cod_veiculo], from: arguments[:di], to: arguments[:df]) },
      trips: ->(client, _arguments) { client.trips },
      trip: ->(client, arguments) { client.trip(arguments[:cod_viagem]) },
      trip_temperatures: ->(client, _arguments) { client.trip_temperatures },
      route_templates: ->(client, _arguments) { client.route_templates },
      last_positions: ->(client, arguments) { client.last_positions(with_trip: arguments[:statusViagem]) },
      last_position: ->(client, arguments) { client.last_position(arguments[:cod_veiculo], with_trip: arguments[:statusViagem]) },
      position_history: ->(client, arguments) { client.position_history(arguments[:cod_veiculo], from: arguments[:di], to: arguments[:df]) },
    }.freeze

    class << self
      def call(endpoint, arguments, client: Client.new)
        new(endpoint, arguments, client).call
      end

      def executable?(key)
        QUERIES.key?(key.to_sym)
      end
    end

    def initialize(endpoint, arguments, client)
      @endpoint = endpoint
      @arguments = arguments
      @client = client
    end

    def call
      query = QUERIES.fetch(endpoint.key) { raise NotExecutableError, endpoint.key.to_s }

      JSON.pretty_generate(serialize(query.call(client, arguments)))
    end

    private

    attr_reader :endpoint, :arguments, :client

    def serialize(result)
      result.is_a?(Array) ? result.map { |item| Entity.serialize(item) } : Entity.serialize(result)
    end
  end
end
