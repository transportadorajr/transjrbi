module Gerensat
  class SensorReading < Entity
    attribute :range_code, field: %w[faixa id], type: :integer
    attribute :range_name, field: %w[faixa nome], type: :string
    attribute :range_minimum, field: %w[faixa min], type: :float
    attribute :range_maximum, field: %w[faixa max], type: :float
    attribute :value, field: 'valor', type: :float
    attribute :status, field: 'status', type: :string
  end
end
