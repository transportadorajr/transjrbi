module Gerensat
  class ActiveTrip < Entity
    attribute :code, field: 'id', type: :integer
    attribute :itinerary, field: 'itinerario', type: :string
    attribute :load_status, field: 'cv', type: :enum, of: Cargo::STATUSES
    attribute :requested_at, field: 'ins_data', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :temperature_range, field: 'temperatura_faixa', type: TripTemperatureRange
    attribute :progress, field: 'transittime', type: TripProgress
  end
end
