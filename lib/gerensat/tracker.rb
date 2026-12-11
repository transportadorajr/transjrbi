module Gerensat
  class Tracker < Entity
    attribute :code, field: 'cod_rastreador', type: :integer
    attribute :serial, field: 'cb', type: :string
    attribute :system, field: 'sistema', type: :string
  end
end
