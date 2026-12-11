module Gerensat
  class TripTemperature < Entity
    attribute :recorded_at, field: 'dh', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :ignition, field: 'ign', type: :string
    attribute :latitude, field: 'lat', type: :float
    attribute :longitude, field: 'lng', type: :float
    attribute :position, field: 'pos', type: :string
    attribute :reference, field: 'ref', type: :string
    attribute :sensor1, field: 'st1', type: SensorReading
    attribute :sensor2, field: 'st2', type: SensorReading
    attribute :sensor3, field: 'st3', type: SensorReading
    attribute :speed, field: 'vel', type: :integer
    attribute :plate, field: 'placa', type: :string
    attribute :driver, field: 'motorista', type: :string
    attribute :vehicle_code, field: 'cod_veiculo', type: :integer
    attribute :driver_code, field: 'cod_motorista', type: :integer
  end
end
