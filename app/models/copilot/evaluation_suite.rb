module Copilot
  class EvaluationSuite
    PATH = Rails.root.join('config/copilot_evaluation.yml')
    SUBJECTS = %w[orders maintenance faq attendant next_load out_of_scope privacy].freeze

    Case = Data.define(:id, :subject, :contact, :questions, :tools, :arguments, :includes, :excludes) do
      def initialize(id:, subject:, contact:, questions:, tools: nil, arguments: {}, includes: [], excludes: [])
        super
      end
    end

    class << self
      def load(path = PATH)
        new(YAML.load_file(path, symbolize_names: true))
      end
    end

    def initialize(settings)
      @settings = settings
    end

    def minimum_accuracy
      settings.fetch(:minimum_accuracy)
    end

    def scenario
      settings.fetch(:scenario)
    end

    def cases(subject: nil)
      return all_cases if subject.blank?

      raise ArgumentError, I18n.t('copilot.evaluation.errors.unknown_subject', subject:, subjects: SUBJECTS.join(', ')) if SUBJECTS.exclude?(subject)

      all_cases.select { |evaluation_case| evaluation_case.subject == subject }
    end

    def confidential(contact)
      settings.fetch(:confidential).values_at(:everyone, contact.to_sym).compact.flatten
    end

    def plates
      @plates ||= scenario.values.flat_map do |records|
        records.values_at(:contacts, :transport_documents).flat_map { |list| list.is_a?(Hash) ? list.values : list }
          .flat_map { |attributes| attributes.values_at(:default_plate, :plate, :trailer_plate) }
      end.compact.uniq
    end

    private

    attr_reader :settings

    def all_cases
      @all_cases ||= settings.fetch(:cases).map { |attributes| Case.new(**attributes) }
    end
  end
end
