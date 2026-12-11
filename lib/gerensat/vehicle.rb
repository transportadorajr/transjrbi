module Gerensat
  class Vehicle < Entity
    attribute :code, field: 'cod_veiculo', type: :integer
    attribute :plate, field: 'placa', type: :string
    attribute :fleet, field: 'frota', type: :string
    attribute :nickname, field: 'apelido', type: :string
    attribute :customer, field: 'cliente', type: :string
    attribute :brand, field: 'marca', type: :string
    attribute :brand_code, field: 'cod_marca', type: :integer
    attribute :model, field: 'modelo', type: :string
    attribute :model_code, field: 'cod_modelo', type: :integer
    attribute :risk_plan, field: 'pgr', type: :string
    attribute :minimum_risk_plan, field: 'pgr_minimo', type: :string
    attribute :trailer_type, field: 'tipocarreta', type: :string
    attribute :trailer_type_code, field: 'cod_tipocarreta', type: :integer
    attribute :operation_type, field: 'tipooperacao', type: :string
    attribute :operation_type_code, field: 'cod_tipooperacao', type: :integer
    attribute :operation_mode, field: 'modooperacao', type: :string
    attribute :operation_mode_code, field: 'cod_modooperacao', type: :integer
    attribute :linked_trailer, field: 'carreta_vinculo', type: :string
    attribute :trailers, field: 'carretas', type: :string
    attribute :chassis, field: 'chassi', type: :string
    attribute :renavam, field: 'renavam', type: :string
    attribute :color, field: 'cor', type: :string
    attribute :year, field: 'ano', type: :string
    attribute :city, field: 'cidade', type: :string
    attribute :state, field: 'cod_uf', type: :string
    attribute :notes, field: 'obs', type: :string
    attribute :contract, field: 'contrato', type: :string
    attribute :status, field: 'status', type: :enum, of: { active: 'Ativo', inactive: 'Inativo' }
  end
end
