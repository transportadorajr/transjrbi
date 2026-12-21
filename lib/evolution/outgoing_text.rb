module Evolution
  class OutgoingText < Entity
    attribute :phone, field: 'number', type: :string
    attribute :text, type: :string
  end
end
