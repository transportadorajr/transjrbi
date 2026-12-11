module Gerensat
  class RiskPlan < Entity
    attribute :code, field: 'cod_pgr', type: :integer
    attribute :name, field: 'nome', type: :string
  end
end
