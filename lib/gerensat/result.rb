module Gerensat
  class Result < Entity
    attribute :message, field: 'result', type: :string
    attribute :id, field: 'id', type: :integer
    attribute :warning, field: 'aviso', type: :string
  end
end
