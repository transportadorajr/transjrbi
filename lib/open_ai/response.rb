module OpenAi
  class Response < Entity
    MESSAGE_TYPE = 'message'.freeze
    STATUSES = {
      completed: 'completed', incomplete: 'incomplete', failed: 'failed', in_progress: 'in_progress', queued: 'queued', cancelled: 'cancelled'
    }.freeze

    attribute :id, type: :string
    attribute :model, type: :string
    attribute :status, type: :enum, of: STATUSES
    attribute :incomplete_reason, field: %w[incomplete_details reason], type: :string
    attribute :error_message, field: %w[error message], type: :string
    attribute :output, type: :array, of: OutputItem
    attribute :usage, type: Usage

    def text
      contents.filter_map(&:text).join.presence
    end

    def refusal
      contents.filter_map(&:refusal).join.presence
    end

    def refused?
      refusal.present?
    end

    def tool_calls
      ToolCall.wrap_many(items(ToolCall::TYPE))
    end

    private

    def items(type)
      Array(output).select { |item| item.type == type }
    end

    def contents
      items(MESSAGE_TYPE).flat_map { |item| Array(item.contents) }
    end
  end
end
