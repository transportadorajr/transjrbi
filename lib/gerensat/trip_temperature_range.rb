module Gerensat
  class TripTemperatureRange < Entity
    attribute :code, field: 'cod_faixa_temperatura1', type: :integer
    attribute :name, field: 'nome1', type: :string
  end
end
