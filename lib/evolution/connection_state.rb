module Evolution
  class ConnectionState < Entity
    attribute :instance_name, field: %w[instance instanceName], type: :string
    attribute :state, field: %w[instance state], type: :enum, of: CONNECTION_STATES
  end
end
