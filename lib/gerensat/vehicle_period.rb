module Gerensat
  class VehiclePeriod < Entity
    attribute :vehicle_code, field: 'cod_veiculo', type: :integer
    attribute :from, field: 'di', type: :date, of: '%Y-%m-%d'
    attribute :to, field: 'df', type: :date, of: '%Y-%m-%d'
  end
end
