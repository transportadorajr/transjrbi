module Gerensat
  class PositionQuery < Entity
    attribute :with_trip, field: 'statusViagem', type: :boolean
  end
end
