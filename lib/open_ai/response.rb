module OpenAi
  class Response < Entity
    MESSAGE_TYPE = 'message'.freeze
    TEXT_TYPE = 'output_text'.freeze
    REFUSAL_TYPE = 'refusal'.freeze
    STATUSES = {
      completed: 'completed', incomplete: 'incomplete', failed: 'failed', in_progress: 'in_progress', queued: 'queued', cancelled: 'cancelled'
    }.freeze

    attribute :id, type: :string
    attribute :model, type: :string
    attribute :status, type: :enum, of: STATUSES
    attribute :incomplete_reason, field: %w[incomplete_details reason], type: :string
    attribute :error_message, field: %w[error message], type: :string
    attribute :output
    attribute :usage, type: Usage

    def text
      contents(TEXT_TYPE).pluck('text').join.presence
    end

    def refusal
      contents(REFUSAL_TYPE).pluck('refusal').join.presence
    end

    def refused?
      refusal.present?
    end

    def tool_calls
      ToolCall.wrap_many(items(ToolCall::TYPE))
    end

    private

    def items(type)
      Array(output).select { |item| item['type'] == type }
    end

    def contents(type)
      items(MESSAGE_TYPE).flat_map { |item| Array(item['content']) }.select { |content| content['type'] == type }
    end
  end
end
