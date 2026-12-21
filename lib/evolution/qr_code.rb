module Evolution
  class QrCode < Entity
    attribute :code, type: :string
    attribute :base64, type: :string
    attribute :pairing_code, field: 'pairingCode', type: :string
    attribute :count, type: :integer
    attribute :state, field: %w[instance state], type: :enum, of: CONNECTION_STATES
  end
end
