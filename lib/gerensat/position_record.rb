module Gerensat
  class PositionRecord < Entity
    attribute :code, field: 'cod', type: :integer
    attribute :recorded_at, field: 'dh', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :position, field: 'pos', type: :string
    attribute :reference, field: 'ref', type: :string
    attribute :speed, field: 'vel', type: :integer
    attribute :ignition, field: 'ign', type: :string
    attribute :latitude, field: 'lat', type: :float
    attribute :longitude, field: 'lng', type: :float
    attribute :distance_meters, field: 'distancia', type: :integer
    attribute :duration_seconds, field: 'tempo', type: :integer
  end
end
