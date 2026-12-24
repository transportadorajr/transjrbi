module Whatsapp
  class Result < Entity
    attribute :success, type: :boolean
    attribute :external_id, field: 'id', type: :string
  end
end
