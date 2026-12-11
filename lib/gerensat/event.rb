module Gerensat
  class Event < Entity
    attribute :code, field: 'cod_evento', type: :integer
    attribute :event_type_code, field: 'cod_tipoevento', type: :integer
    attribute :event_type, field: 'tipoevento', type: :string
    attribute :occurred_at, field: 'ins_data', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :vehicle_code, field: 'cod_veiculo', type: :integer
    attribute :tracker_code, field: 'cod_rastreador', type: :integer
    attribute :plate, field: 'placa', type: :string
    attribute :customer, field: 'cliente', type: :string
    attribute :position, field: 'posicao', type: :string
    attribute :latitude, field: 'lat', type: :float
    attribute :longitude, field: 'lng', type: :float
    attribute :procedure_code, field: 'cod_procedimento', type: :integer
    attribute :procedure, field: 'procedimento', type: :string
    attribute :handling_seconds, field: 'tempo_tratamento_seg', type: :integer
  end
end
