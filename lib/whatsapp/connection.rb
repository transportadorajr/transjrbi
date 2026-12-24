module Whatsapp
  class Connection < Entity
    attribute :status, field: 'connection', type: :enum, of: { connecting: 'connecting', open: 'open', closed: 'closed' }
  end
end
