module Whatsapp
  class Registration < Entity
    attribute :external_id, field: 'id', type: :string
    attribute :name, type: :string
    attribute :webhook_url, field: 'webhookUrl', type: :string
    attribute :webhook_token, field: 'webhookToken', type: :string
    attribute :api_token, field: 'apiToken', type: :string
  end
end
