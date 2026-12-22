module OpenAi
  class OutputContent < Entity
    attribute :type, type: :string
    attribute :text, type: :string
    attribute :refusal, type: :string
  end
end
