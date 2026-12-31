module Evolution
  class InstanceDetails < Entity
    attribute :name, field: 'instanceName', type: :string
    attribute :external_id, field: 'instanceId', type: :string
    attribute :integration, type: :string
    attribute :status, type: :enum, of: CONNECTION_STATES
  end
end
