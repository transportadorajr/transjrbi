module Gerensat
  class Cargo < Entity
    STATUSES = { loaded: 'Carregado', unloaded: 'Vazio' }.freeze

    attribute :value, field: 'valor', type: :decimal
    attribute :status, field: 'cv', type: :enum, of: STATUSES
    attribute :shipper, field: 'embarcador', type: :integer
  end
end
