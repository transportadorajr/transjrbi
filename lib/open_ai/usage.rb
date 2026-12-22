module OpenAi
  class Usage < Entity
    attribute :input_tokens, type: :integer
    attribute :cached_tokens, field: %w[input_tokens_details cached_tokens], type: :integer
    attribute :output_tokens, type: :integer
    attribute :reasoning_tokens, field: %w[output_tokens_details reasoning_tokens], type: :integer
    attribute :total_tokens, type: :integer
  end
end
