module Evolution
  class ConnectionUpdate < Entity
    REFUSED = :refused
    TIME_FORMAT = '%Y-%m-%dT%H:%M:%S.%LZ'.freeze

    attribute :state, field: %w[data state], type: :enum, of: CONNECTION_STATES.merge(REFUSED => 'refused')
    attribute :reason, field: %w[data statusReason], type: :string
    attribute :instance_id, field: 'instanceId', type: :integer
    attribute :reported_at, field: 'date_time', type: :datetime, of: TIME_FORMAT

    def status
      state == REFUSED ? :closed : state
    end

    def summary(instance)
      self.class.new(state:, reason:, reported_at:, instance_id: instance.id)
    end
  end
end
