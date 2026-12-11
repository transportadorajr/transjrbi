module Gerensat
  class VehicleModel < Entity
    attribute :code, field: 'cod_modelo', type: :integer
    attribute :name, field: 'nome', type: :string
    attribute :brand_code, field: 'cod_marca', type: :integer
    attribute :brand, field: 'marca', type: :string
  end
end
