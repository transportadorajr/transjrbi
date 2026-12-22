module OpenAi
  class ResponseRequest < Entity
    attribute :model, type: :string
    attribute :instructions, type: :string
    attribute :input, type: :array, of: Entity
    attribute :tools, type: :array, of: Tool
    attribute :max_output_tokens, type: :integer
    attribute :store, type: :boolean
    attribute :include, type: :array, of: :string
  end
end
