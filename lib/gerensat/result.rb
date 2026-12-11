module Gerensat
  class Result < Entity
    attribute :message, field: 'result', type: :string
    attribute :id, field: 'id', type: :integer
  end
end
