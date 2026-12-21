module Whatsapp
  class IncomingMessage < Entity
    attribute :client_id, field: 'clientId', type: :string
    attribute :tenant_id, field: 'tenantId', type: :integer
    attribute :provider, type: :enum, of: { river_whatsapp: 'river_whatsapp', evolution: 'evolution' }
    attribute :external_id, field: 'id', type: :string
    attribute :sender, field: 'from', type: :string
    attribute :phone, type: :string
    attribute :sender_name, field: 'pushName', type: :string
    attribute :content_type, field: 'type', type: :string
    attribute :body, field: 'text', type: :string
    attribute :timestamp, type: :integer

    def sent_at
      timestamp && Time.zone.at(timestamp)
    end
  end
end
