module Gerensat
  class MonitoringRequest < Entity
    attribute :vehicle_code, field: %w[veiculo cod_veiculo], type: :integer
    attribute :trailer_plate, field: %w[carretas carreta1], type: :string
    attribute :driver_code, field: %w[motorista cod_motorista], type: :integer
    attribute :route, field: 'rota', type: Route
    attribute :temperature_range1_code, field: %w[temperatura_faixa cod_faixa_temperatura1], type: :integer
    attribute :temperature_range2_code, field: %w[temperatura_faixa cod_faixa_temperatura2], type: :integer
    attribute :temperature_range3_code, field: %w[temperatura_faixa cod_faixa_temperatura3], type: :integer
    attribute :goods_type, field: %w[viagem tipo_mercadoria], type: :integer
    attribute :cargo, field: 'carga', type: Cargo
  end
end
