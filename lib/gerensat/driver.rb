module Gerensat
  class Driver < Entity
    attribute :code, field: 'cod_motorista', type: :integer
    attribute :name, field: 'nome', type: :string
    attribute :cpf, field: 'cpf', type: :string
    attribute :document, field: 'documento', type: :string
    attribute :nationality, field: 'nacionalidade', type: :string
    attribute :customer, field: 'cliente', type: :string
    attribute :plate, field: 'placa', type: :string
    attribute :mobile, field: 'celular', type: :string
    attribute :contract, field: 'contrato', type: :string
    attribute :password, field: 'senha', type: :string
    attribute :vehicle_code, field: 'cod_veiculo', type: :integer
    attribute :mobile_country_code, field: 'cod_codigo_telefone_pais', type: :integer
    attribute :phone_country_code, field: 'cod_codigo_telefone_pais_fone', type: :integer
  end
end
