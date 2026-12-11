module Gerensat
  class Waypoint < Entity
    attribute :name, field: 'nome', type: :string
    attribute :latitude, field: 'lat', type: :float
    attribute :longitude, field: 'lng', type: :float
    attribute :radius, field: 'raio', type: :string
  end
end
