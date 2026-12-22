module OpenAi
  class ToolCall < Entity
    TYPE = 'function_call'.freeze

    attribute :call_id, type: :string
    attribute :name, type: :string
    attribute :encoded_arguments, field: 'arguments', type: :string

    def arguments
      parsed = JSON.parse(encoded_arguments.to_s)
      raise invalid_arguments_error unless parsed.is_a?(Hash)

      parsed
    rescue JSON::ParserError
      raise invalid_arguments_error
    end

    private

    def invalid_arguments_error
      InvalidArgumentsError.new(I18n.t('open_ai.errors.invalid_arguments', name:))
    end
  end
end
