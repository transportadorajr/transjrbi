module Gerensat
  class Brand < Entity
    attribute :code, field: 'cod_marca', type: :integer
    attribute :name, field: 'nome', type: :string
    attribute :models_count, field: 'modelos', type: :integer
  end
end
