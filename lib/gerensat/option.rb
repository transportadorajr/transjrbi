module Gerensat
  class Option < Entity
    attribute :id, field: 'id', type: :integer
    attribute :label, field: 'label', type: :string
  end
end
