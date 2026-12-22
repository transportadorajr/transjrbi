module Copilot
  class GenerateAnswerCommand
    MAX_ROUNDS = 5

    class << self
      def call(message, image_url: nil)
        new(message, image_url:).call
      end
    end

    def initialize(message, image_url: nil)
      @message = message
      @contact = message.conversation.contact
      @input = BuildHistoryCommand.call(message, image_url:)
    end

    def call
      MAX_ROUNDS.times do
        response = respond
        return final_answer(response) if response.tool_calls.empty?

        @input += [*response.output, *response.tool_calls.map { |tool_call| run(tool_call) }]
      end

      failure(I18n.t('copilot.errors.too_many_rounds'))
    end

    private

    attr_reader :message, :contact, :input

    def client
      @client ||= OpenAi::Client.for(contact.tenant)
    end

    def respond
      client.respond(instructions:, input:, tools: ExecuteToolCommand.definitions).tap { |response| message.register_usage(response.usage) }
    end

    def instructions
      I18n.t(
        'copilot.prompt', today: I18n.l(Time.current, format: '%A, %d/%m/%Y %H:%M'), name: contact.name,
                          profile: I18n.t("enums.copilot/contact.profile_type.#{contact.profile_type}")
      )
    end

    def final_answer(response)
      return failure(response.refusal) if response.refused?
      return failure(I18n.t('copilot.errors.incomplete', reason: response.incomplete_reason || '-')) if response.incomplete? || response.text.blank?

      response.text
    end

    def failure(reason)
      message.update!(error_message: reason)

      I18n.t('copilot.replies.not_understood')
    end

    def run(tool_call)
      arguments = tool_call.arguments
      result = ExecuteToolCommand.call(contact, tool_call.name, arguments)
      register(tool_call, arguments, result)

      OpenAi::ToolResult.for(tool_call, result)
    rescue OpenAi::InvalidArgumentsError
      result = { status: :invalid_arguments }
      register(tool_call, {}, result)

      OpenAi::ToolResult.for(tool_call, result)
    end

    def register(tool_call, arguments, result)
      message.update!(tools_used: message.tools_used + [{ name: tool_call.name, arguments:, status: result[:status] }])
    end
  end
end
