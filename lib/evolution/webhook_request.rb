module Evolution
  class WebhookRequest < Entity
    attribute :enabled, field: %w[webhook enabled], type: :boolean
    attribute :url, field: %w[webhook url], type: :string
    attribute :events, field: %w[webhook events], type: :array, of: :string
    attribute :by_events, field: %w[webhook byEvents], type: :boolean
    attribute :base64, field: %w[webhook base64], type: :boolean
    attribute :authorization, field: %w[webhook headers Authorization], type: :string
  end
end
