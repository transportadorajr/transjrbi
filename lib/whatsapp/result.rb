module Whatsapp
  class Result < Entity
    attribute :success, type: :boolean
    attribute :message, type: :string
  end
end
