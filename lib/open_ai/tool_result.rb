module OpenAi
  class ToolResult < Entity
    TYPE = 'function_call_output'.freeze

    attribute :type, type: :string
    attribute :call_id, type: :string
    attribute :output, type: :string

    class << self
      def for(tool_call, result)
        new(type: TYPE, call_id: tool_call.call_id, output: result.to_json)
      end
    end
  end
end
