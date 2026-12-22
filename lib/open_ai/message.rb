module OpenAi
  class Message < Entity
    attribute :role, type: :enum, of: { user: 'user', assistant: 'assistant' }
    attribute :content, type: :string
  end
end
