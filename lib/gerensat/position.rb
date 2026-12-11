module Gerensat
  class Position < Entity
    attribute :vehicle_code, field: 'cod_veiculo', type: :integer
    attribute :plate, field: 'placa', type: :string
    attribute :tracker_code, field: 'cod_rastreador', type: :integer
    attribute :customer, field: 'cliente', type: :string
    attribute :recorded_at, field: 'datahora', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :latitude, field: 'lat', type: :float
    attribute :longitude, field: 'lng', type: :float
    attribute :heading, field: 'angulo', type: :integer
    attribute :status, field: 'status', type: :string
    attribute :ignition, field: 'ignicao', type: :string
    attribute :position, field: 'posicao', type: :string
    attribute :reference, field: 'referencia', type: :string
    attribute :speed, field: 'velocidade', type: :integer
    attribute :trip, field: 'viagem', type: ActiveTrip
    attribute :driver, field: 'motorista', type: PositionDriver
  end
end
