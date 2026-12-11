module Gerensat
  class PositionDriver < Entity
    attribute :code, field: 'id', type: :integer
    attribute :name, field: 'nome', type: :string
    attribute :mobile, field: 'celular', type: :string
  end
end
