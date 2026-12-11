module Gerensat
  class TemperatureRange < Entity
    attribute :code, field: 'cod_faixa_temperatura', type: :integer
    attribute :name, field: 'nome', type: :string
    attribute :customer, field: 'cliente', type: :string
    attribute :minimum, field: 'minimo', type: :float
    attribute :maximum, field: 'maximo', type: :float
    attribute :delay, field: 'delay', type: :integer
  end
end
