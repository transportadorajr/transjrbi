module Gerensat
  class Route < Entity
    attribute :template_code, field: 'cod_modelo_rota', type: :integer
    attribute :markers, field: 'marcadores', type: :array, of: Waypoint
    attribute :polyline, field: 'polilinha', type: :string
    attribute :duration_seconds, field: 'tempo', type: :integer
    attribute :distance_meters, field: 'distancia', type: :integer
  end
end
