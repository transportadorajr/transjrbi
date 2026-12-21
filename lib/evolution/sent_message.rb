module Evolution
  class SentMessage < Entity
    attribute :external_id, field: %w[key id], type: :string
    attribute :remote_jid, field: %w[key remoteJid], type: :string
    attribute :from_me, field: %w[key fromMe], type: :boolean
    attribute :status, type: :string
    attribute :message_type, field: 'messageType', type: :string
  end
end
