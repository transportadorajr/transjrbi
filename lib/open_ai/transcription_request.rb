module OpenAi
  class TranscriptionRequest < Entity
    attribute :file
    attribute :model, type: :string
    attribute :languages, type: :array, of: :string
    attribute :keywords, type: :array, of: :string
    attribute :response_format, type: :string
  end
end
