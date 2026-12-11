module Gerensat
  class RouteTemplate < Entity
    attribute :code, field: 'cod', type: :integer
    attribute :description, field: 'descricao', type: :string
    attribute :origin, field: 'origem', type: :string
    attribute :destination, field: 'destino', type: :string
  end
end
