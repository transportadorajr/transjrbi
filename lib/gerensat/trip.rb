module Gerensat
  class Trip < Entity
    attribute :code, field: %w[viagem cod_viagem], type: :integer
    attribute :itinerary, field: %w[viagem itinerario], type: :string
    attribute :waypoints, field: %w[viagem pontos_passagem], type: :array, of: Waypoint
    attribute :load_status, field: %w[viagem cv], type: :enum, of: Cargo::STATUSES
    attribute :distance, field: %w[viagem distancia], type: :integer
    attribute :requested_at, field: %w[viagem data_solicitacao], type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :temperature_range, field: %w[viagem temperatura_faixa], type: TripTemperatureRange
    attribute :vehicle, field: 'veiculo', type: Vehicle
    attribute :tracker, field: 'rastreador', type: Tracker
    attribute :driver, field: 'motorista', type: Driver
    attribute :risk_plan, field: 'pgr', type: RiskPlan
    attribute :cargo, field: 'carga', type: Cargo
  end
end
