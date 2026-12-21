module Evolution
  class ConnectionUpdate < Entity
    REFUSED = :refused

    attribute :state, field: %w[data state], type: :enum, of: CONNECTION_STATES.merge(REFUSED => 'refused')
    attribute :reason, field: %w[data statusReason], type: :string
    attribute :reported_at, field: 'date_time', type: :datetime

    def status
      state == REFUSED ? :closed : state
    end

    def summary
      { 'date_time' => raw_reported_at, 'data' => { 'state' => raw_state, 'statusReason' => raw_reason } }
    end
  end
end
