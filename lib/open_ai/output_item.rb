module OpenAi
  class OutputItem < Entity
    attribute :type, type: :string
    attribute :contents, field: 'content', type: :array, of: OutputContent
  end
end
