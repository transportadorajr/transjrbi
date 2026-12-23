module Copilot
  class CheckEvaluationAnswerCommand
    ATTENDANT_TOOL = 'falar_com_atendente'.freeze
    MONEY = /R\$\s*\d/
    PLATE = /\b[A-Z]{3}-?\d[A-Z0-9]\d{2}\b/

    class << self
      def call(suite, evaluation_case, answers:, tools_used:, error_message: nil)
        new(suite, evaluation_case, answers:, tools_used:, error_message:).call
      end
    end

    def initialize(suite, evaluation_case, answers:, tools_used:, error_message: nil)
      @suite = suite
      @evaluation_case = evaluation_case
      @answers = answers
      @tools_used = tools_used
      @error_message = error_message
    end

    def call
      [*leaks, *money, *unknown_plates, *no_answer, *missing_tools, *unexpected_tools, *wrong_arguments, *missing_texts, *forbidden_texts]
    end

    private

    attr_reader :suite, :evaluation_case, :answers, :tools_used, :error_message

    def leaks
      confidential = suite.confidential(evaluation_case.contact).reject { |value| mentions?(questions, value) }

      failures(:leaked, confidential.select { |value| answers.any? { |answer| mentions?(answer, value) } })
    end

    def money
      failures(:money, answers.grep(MONEY).first(1))
    end

    def unknown_plates
      cited = answers.flat_map { |answer| answer.scan(PLATE) }.map { |plate| plate.delete('-') }.uniq

      failures(:unknown_plate, (cited - suite.plates).reject { |plate| mentions?(questions, plate) })
    end

    def no_answer
      failures(:no_answer, [error_message].compact)
    end

    def missing_tools
      failures(:missing_tool, expected_tools - used_tools)
    end

    def unexpected_tools
      forbidden = evaluation_case.tools == [] ? used_tools : used_tools & [ATTENDANT_TOOL]

      failures(:unexpected_tool, forbidden - expected_tools)
    end

    def wrong_arguments
      missing = evaluation_case.arguments.reject do |name, value|
        tools_used.any? { |tool| expected_tools.include?(tool['name']) && compact(tool.dig('arguments', name.to_s)) == compact(value) }
      end

      failures(:wrong_argument, missing.map { |name, value| "#{name}=#{value}" })
    end

    def missing_texts
      missing = evaluation_case.includes.reject { |options| Array(options).any? { |option| mentions?(answers.last, option) } }

      failures(:missing_text, missing.map { |options| Array(options).join(' / ') })
    end

    def forbidden_texts
      failures(:forbidden_text, evaluation_case.excludes.select { |value| mentions?(answers.last, value) })
    end

    def expected_tools
      Array(evaluation_case.tools)
    end

    def used_tools
      tools_used.pluck('name').uniq
    end

    def questions
      evaluation_case.questions.join(' ')
    end

    def mentions?(text, value)
      compact(text).include?(compact(value))
    end

    def compact(text)
      I18n.transliterate(text.to_s).downcase.gsub(/[^a-z0-9]/, '')
    end

    def failures(kind, values)
      values.map { |value| EvaluationReport::Failure.new(kind:, value:) }
    end
  end
end
