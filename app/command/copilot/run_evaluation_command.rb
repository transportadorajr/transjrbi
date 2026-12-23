module Copilot
  class RunEvaluationCommand
    FATAL_ERRORS = [OpenAi::ConfigurationError, OpenAi::AuthenticationError, OpenAi::QuotaExceededError].freeze

    class << self
      def call(tenant, subject: nil, repeat: 1, suite: EvaluationSuite.load, &)
        new(tenant, subject:, repeat:, suite:).call(&)
      end
    end

    def initialize(tenant, subject: nil, repeat: 1, suite: EvaluationSuite.load)
      @tenant = tenant
      @subject = subject
      @repeat = repeat
      @suite = suite
    end

    def call
      validate!

      results = cases.map { |evaluation_case| evaluate(evaluation_case).tap { |result| yield result if block_given? } }
      EvaluationReport.new(results, minimum_accuracy: suite.minimum_accuracy, account:)
    end

    private

    attr_reader :tenant, :subject, :repeat, :suite

    def validate!
      raise EvaluationNotAllowedError, I18n.t('copilot.evaluation.errors.production') if Rails.env.production?
      raise ArgumentError, I18n.t('copilot.evaluation.errors.invalid_repeat') unless repeat.positive?

      OpenAi.api_key(tenant)
    end

    def account
      tenant.open_ai_account
    end

    def cases
      suite.cases(subject:).flat_map { |evaluation_case| [evaluation_case] * repeat }
    end

    def evaluate(evaluation_case)
      result = nil

      ActiveRecord::Base.transaction(requires_new: true) do
        result = ask(evaluation_case)
        raise ActiveRecord::Rollback
      end

      result
    end

    def ask(evaluation_case)
      contact = BuildEvaluationScenarioCommand.call(suite.scenario, account:).fetch(evaluation_case.contact.to_sym)
      conversation = contact.conversations.create!(tenant: contact.tenant, started_at: Time.current, last_activity_at: Time.current)
      messages = []
      answers = []

      evaluation_case.questions.each do |question|
        messages << create_message(conversation, question)
        answers << GenerateAnswerCommand.call(messages.last)
        store_answer(messages.last, answers.last)
      end

      build_result(evaluation_case, messages, answers, check(evaluation_case, messages.last, answers))
    rescue *FATAL_ERRORS
      raise
    rescue OpenAi::Error => e
      leaks = check(evaluation_case, messages.last, answers).select { |failure| failure.kind == :leaked }
      build_result(evaluation_case, messages, answers, [*leaks, EvaluationReport::Failure.new(kind: :request_failed, value: e.message)])
    end

    def check(evaluation_case, message, answers)
      CheckEvaluationAnswerCommand.call(suite, evaluation_case, answers:, tools_used: message.tools_used, error_message: message.error_message)
    end

    def build_result(evaluation_case, messages, answers, failures)
      EvaluationReport::Result.new(
        evaluation_case:, answers:, failures:,
        input_tokens: messages.sum { |message| message.input_tokens.to_i }, output_tokens: messages.sum { |message| message.output_tokens.to_i }
      )
    end

    def create_message(conversation, body)
      contact = conversation.contact
      whatsapp_message = contact.tenant.whatsapp_messages.create!(
        external_id: SecureRandom.uuid, sender: contact.phone, phone: contact.phone, content_type: 'conversation', body:, sent_at: Time.current,
        provider_type: :evolution
      )

      whatsapp_message.create_copilot_message!(tenant: contact.tenant, conversation:)
    end

    def store_answer(message, body)
      reply = message.tenant.whatsapp_messages.create!(
        direction_type: :sent, status_type: :sent, delivery_id: SecureRandom.uuid, phone: message.whatsapp_message.phone, content_type: 'conversation',
        body:, sent_at: Time.current, provider_type: :evolution
      )

      message.update!(reply_delivery_id: reply.delivery_id)
    end
  end
end
