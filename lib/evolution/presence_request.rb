module Evolution
  class PresenceRequest < Entity
    attribute :phone, field: 'number', type: :string
    attribute :presence, type: :enum, of: { composing: 'composing' }
    attribute :delay, type: :integer
  end
end
