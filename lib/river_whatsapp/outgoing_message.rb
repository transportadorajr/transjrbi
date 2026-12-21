module RiverWhatsapp
  class OutgoingMessage < Entity
    attribute :phone, type: :string
    attribute :text, field: 'message', type: :string
  end
end
