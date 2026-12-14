module Whatsapp
  class Connection < Entity
    attribute :status, field: 'connection', type: :enum, of: { connecting: 'connecting', qr: 'qr', open: 'open', closed: 'closed' }
  end
end
