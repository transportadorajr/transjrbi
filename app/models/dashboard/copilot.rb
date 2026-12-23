module Dashboard
  class Copilot
    SUBJECTS = %w[ordens_e_infos agenda_manutencao duvidas_frequentes falar_com_atendente].freeze
    LOOKUP_SUBJECTS = (SUBJECTS - %w[falar_com_atendente]).freeze
    FAQ_SUBJECT = 'duvidas_frequentes'.freeze
    FOUND = 'ok'.freeze
    CONCLUSIVE_STATUSES = [FOUND, 'not_found'].freeze
    PRICED_TOKENS = 1_000_000
    SORT_VALUES = {
      'question' => ->(question) { I18n.transliterate(question.text).downcase },
      'count' => ->(question) { question.count },
      'not_found_count' => ->(question) { question.not_found_count },
    }.freeze

    Question = Data.define(:text, :count, :not_found_count)
    Search = Data.define(:key, :text, :found)

    def initialize(messages, period:, account: nil)
      @messages = messages.by_period(period)
      @period = period
      @account = account
    end

    def messages_count
      daily_counts.values.sum
    end

    def errors_count
      @errors_count ||= messages.where.not(error_message: nil).count
    end

    def input_tokens
      @input_tokens ||= messages.sum(:input_tokens)
    end

    def output_tokens
      @output_tokens ||= messages.sum(:output_tokens)
    end

    def total_tokens
      input_tokens + output_tokens
    end

    def cost
      return unless account&.token_prices?

      Money.from_cents((input_cost_cents + output_cost_cents) / PRICED_TOKENS, OpenAi::Account::PRICE_CURRENCY)
    end

    def not_found_rate
      return if lookups.empty?

      lookups.count { |calls| not_found?(calls) } * BigDecimal('100') / lookups.size
    end

    def daily_data
      daily_counts.select { |date, _count| date <= last_day }
    end

    def subjects_data
      SUBJECTS.index_with { |subject| tool_calls.count { |calls| calls.any? { |call| call['name'] == subject } } }
        .select { |_subject, count| count.positive? }.sort_by { |subject, count| [-count, SUBJECTS.index(subject)] }.to_h
    end

    def questions
      @questions ||= searches.group_by(&:key).values.map { |grouped| build_question(grouped) }
        .sort_by { |question| [-question.count, -question.not_found_count, question.text] }
    end

    def sorted_questions(column, direction)
      value = SORT_VALUES[column.to_s]
      return questions if value.nil?

      sorted = questions.sort_by { |question| [value.call(question), question.text] }
      direction.to_s == 'desc' ? sorted.reverse : sorted
    end

    private

    attr_reader :messages, :period, :account

    def daily_counts
      @daily_counts ||= messages.group_by_day(:created_at, range: period).count
    end

    def last_day
      period.cover?(Date.current) ? Date.current : period.last
    end

    def input_cost_cents
      input_tokens * BigDecimal(account.input_token_price_cents)
    end

    def output_cost_cents
      output_tokens * BigDecimal(account.output_token_price_cents)
    end

    def tool_calls
      @tool_calls ||= messages.order(:created_at, :id).pluck(:tools_used).compact_blank
    end

    def lookups
      @lookups ||= tool_calls.map { |calls| calls.select { |call| LOOKUP_SUBJECTS.include?(call['name']) && conclusive?(call) } }.compact_blank
    end

    def conclusive?(call)
      CONCLUSIVE_STATUSES.include?(call['status'])
    end

    def not_found?(calls)
      calls.none? { |call| call['status'] == FOUND }
    end

    def searches
      lookups.flat_map do |calls|
        calls.select { |call| call['name'] == FAQ_SUBJECT }.group_by { |call| question_key(call) }.except('')
          .map { |key, repeated| Search.new(key:, text: question_text(repeated.first), found: !not_found?(repeated)) }
      end
    end

    def question_text(call)
      call.dig('arguments', 'question').to_s.squish
    end

    def question_key(call)
      I18n.transliterate(question_text(call)).downcase.gsub(/[^a-z0-9\s]/, '').squish
    end

    def build_question(grouped)
      Question.new(text: grouped.first.text, count: grouped.size, not_found_count: grouped.count { |search| !search.found })
    end
  end
end
