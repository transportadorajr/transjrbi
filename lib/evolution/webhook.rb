module Evolution
  class Webhook < Entity
    attribute :external_id, field: 'id', type: :string
    attribute :url, type: :string
    attribute :enabled, type: :boolean
    attribute :events, type: :array, of: :string
    attribute :by_events, field: 'webhookByEvents', type: :boolean
    attribute :base64, field: 'webhookBase64', type: :boolean
  end
end
