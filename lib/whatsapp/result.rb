module Whatsapp
  class Result < Entity
    attribute :success, type: :boolean
    attribute :message, type: :string
    attribute :external_id, field: 'id', type: :string
  end
end
