module Gerensat
  class TripProgress < Entity
    attribute :progress, field: 'andamento', type: :string
    attribute :started_at, field: 'inicioViagem', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :current_leg_started_at, field: 'inicioPercursoAtual', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :estimated_arrival_at, field: 'chegadaEstimada', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :initial_estimated_arrival_at, field: 'chegadaInicialEstimada', type: :datetime, of: '%Y-%m-%d %H:%M:%S'
    attribute :logistic_status, field: 'statusLogistico', type: :string
    attribute :logistic_status_key, field: 'statusLogistico2', type: :string
    attribute :total_distance_meters, field: 'distanciaTotal', type: :integer
    attribute :traveled_distance_meters, field: 'distanciaPercorrida', type: :integer
    attribute :remaining_distance_meters, field: 'distanciaRestanteMetros', type: :integer
    attribute :total_duration_seconds, field: 'tempoTotalViagemSegundos', type: :integer
    attribute :estimated_remaining_driving_time, field: 'tempoRodagemRestanteEstimado', type: :string
  end
end
