module Copilot
  class EvaluationReport
    SCOPE = 'copilot.evaluation'.freeze

    Failure = Data.define(:kind, :value) do
      def initialize(kind:, value: nil)
        super
      end

      def to_s
        I18n.t("#{SCOPE}.failures.#{kind}", value:)
      end
    end

    Result = Data.define(:evaluation_case, :answers, :failures, :input_tokens, :output_tokens) do
      def initialize(evaluation_case:, answers: [], failures: [], input_tokens: 0, output_tokens: 0)
        super
      end

      def status
        kinds = failures.map(&:kind)
        return :passed if kinds.empty?
        return :leaked if kinds.include?(:leaked)

        kinds.include?(:request_failed) ? :errored : :failed
      end

      def to_s
        [headline, *exchanges, *failures.map { |failure| I18n.t("#{SCOPE}.report.failure", text: failure) }].join("\n")
      end

      private

      def headline
        I18n.t("#{SCOPE}.report.case", status: I18n.t("#{SCOPE}.statuses.#{status}"), id: evaluation_case.id, contact: evaluation_case.contact)
      end

      def exchanges
        evaluation_case.questions.zip(answers).flat_map do |question, answer|
          [I18n.t("#{SCOPE}.report.question", text: question), answer && I18n.t("#{SCOPE}.report.answer", text: answer.squish)].compact
        end
      end
    end

    attr_reader :results, :minimum_accuracy

    def initialize(results, minimum_accuracy:, account:)
      @results = results
      @minimum_accuracy = minimum_accuracy
      @account = account
    end

    def approved?
      evaluated.any? && leaks_count.zero? && errors_count.zero? && accuracy >= minimum_accuracy
    end

    def accuracy
      return if evaluated.empty?

      passed(evaluated) * BigDecimal('100') / evaluated.size
    end

    def leaks_count
      results.count { |result| result.status == :leaked }
    end

    def errors_count
      results.count { |result| result.status == :errored }
    end

    def input_tokens
      results.sum(&:input_tokens)
    end

    def output_tokens
      results.sum(&:output_tokens)
    end

    def cost
      account.cost_of(input_tokens:, output_tokens:)
    end

    def to_s
      [accuracy_line, *subject_lines, line(:leaks, count: leaks_count), line(:request_errors, count: errors_count),
       line(:tokens, input: number(input_tokens), output: number(output_tokens)), cost_line, line(approved? ? :approved : :rejected)].compact.join("\n")
    end

    private

    attr_reader :account

    def evaluated
      @evaluated ||= results.reject { |result| result.status == :errored }
    end

    def passed(list)
      list.count { |result| result.status == :passed }
    end

    def accuracy_line
      line(:accuracy, rate: accuracy ? percentage(accuracy) : '-', passed: passed(evaluated), total: evaluated.size, minimum: percentage(minimum_accuracy))
    end

    def subject_lines
      evaluated.group_by { |result| result.evaluation_case.subject }.map do |subject, list|
        line(:subject, subject: I18n.t("#{SCOPE}.subjects.#{subject}"), passed: passed(list), total: list.size)
      end
    end

    def cost_line
      line(:cost, cost: cost.format) if cost
    end

    def line(key, **)
      I18n.t("#{SCOPE}.report.#{key}", **)
    end

    def number(value)
      ActiveSupport::NumberHelper.number_to_delimited(value)
    end

    def percentage(value)
      ActiveSupport::NumberHelper.number_to_percentage(value, precision: 1)
    end
  end
end
