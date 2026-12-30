module Dashboard
  class Goals
    ON_TRACK_RATIO = 1
    ATTENTION_RATIO = BigDecimal('0.9')
    GAUGE_MAX = BigDecimal('1.2')
    GAUGE_ZONES = { behind: ATTENTION_RATIO, attention: ON_TRACK_RATIO - ATTENTION_RATIO, on_track: GAUGE_MAX - ON_TRACK_RATIO }.freeze
    COMPANY_KEY = 'company'.freeze
    THIRD_PARTY_KEY = 'third_party'.freeze
    INTERNATIONAL_KEY = 'international'.freeze
    WITHOUT_GOAL_ROW_KEY = 'without_goal_row'.freeze
    WITHOUT_PLATE_KEY = 'without_plate'.freeze
    DEFAULT_SORT = 'realized'.freeze
    STATUS_RANKS = { behind: 1, attention: 2, on_track: 3 }.freeze
    DIMENSIONS = { 'customer_group' => :customer_groups, 'vehicle' => :vehicles, 'macro_region' => :regions }.freeze
    DEFAULT_DIMENSION = 'customer_group'.freeze
    PLATE_SECTIONS = %i[vehicles trailers].freeze
    BREAKDOWNS = {
      customer_groups: { list_all: true, cut: :customer_group_id, extra_label: 'dashboards.goals.ungrouped' },
      regions: { list_all: false, cut: :macro_region_id, extra_label: 'dashboards.goals.no_region', extra_cut: MacroRegion::OTHERS },
    }.freeze

    Row = Data.define(:key, :label, :goal_cents, :realized_cents, :projected_cents, :cut, :week_goal_cents, :week_realized_cents,
                      :week_months_without_goal, :inactive, :plates) do
      extend ActiveModel::Naming

      def initialize(cut: nil, week_goal_cents: nil, week_realized_cents: nil, week_months_without_goal: [], inactive: false, plates: [], **)
        super
      end

      def inactive?
        inactive
      end

      def confirmation_name
        label
      end

      def week_goal?
        !week_goal_cents.nil?
      end

      def week_partial_goal?
        week_goal? && week_months_without_goal.any?
      end

      def week_complete_goal?
        week_goal? && week_months_without_goal.none?
      end

      def week_missing_cents
        [week_goal_cents - week_realized_cents.to_i, 0].max if week_complete_goal?
      end

      def week_ratio
        week_realized_cents.to_i.to_d / week_goal_cents if week_complete_goal? && week_goal_cents.positive?
      end

      def goal?
        !goal_cents.nil?
      end

      def missing_cents
        [goal_cents - realized_cents, 0].max if goal?
      end

      def ratio
        realized_cents.to_d / goal_cents if goal?
      end

      def projected_ratio
        projected_cents.to_d / goal_cents if goal? && projected_cents
      end

      def gauge_ratio
        projected_ratio || ratio
      end

      def status
        return unless projected_ratio
        return :on_track if projected_ratio >= ON_TRACK_RATIO

        projected_ratio >= ATTENTION_RATIO ? :attention : :behind
      end
    end

    DayRow = Data.define(:date, :goal_cents, :realized_cents, :in_progress) do
      def goal?
        !goal_cents.nil?
      end

      def difference_cents
        realized_cents - goal_cents if goal?
      end

      def hit?
        goal? && realized_cents >= goal_cents
      end

      def status
        return :no_goal unless goal?
        return :hit if hit?

        in_progress ? :in_progress : :missed
      end
    end

    SORT_VALUES = {
      'label' => ->(row) { row.label },
      'realized' => ->(row) { row.realized_cents },
      'ratio' => ->(row) { row.ratio || -1 },
      'status' => ->(row) { [STATUS_RANKS.fetch(row.status, 0), row.projected_ratio || -1] },
    }.freeze

    class << self
      def vehicle_section?(section)
        PLATE_SECTIONS.include?(section)
      end

      def gauge_data
        GAUGE_ZONES.to_h { |status, size| [I18n.t(status, scope: 'goals.statuses'), (size * 100).to_f] }
      end
    end

    def initialize(documents, targets:, pace:, vehicle_ownership: nil, week: nil)
      @documents = documents
      @targets = targets
      @pace = pace
      @vehicle_ownership = vehicle_ownership
      @week = week
    end

    attr_reader :pace, :week

    delegate :month, to: :pace

    def company
      @company ||= build_row(COMPANY_KEY, I18n.t('dashboards.goals.company'), company_goal&.amount_cents, realized_by_plate.values.sum,
                             week_goal_cents: week&.goal_cents(:company), week_realized_cents: (week_realized_by_plate.values.sum if week),
                             week_months_without_goal: week&.months_without_goal(:company) || [])
    end

    def week?
      !week.nil?
    end

    def vehicle_rows(section = :vehicles)
      @vehicle_rows ||= {}
      @vehicle_rows[section] ||= targets.options(section).keys.map do |plate|
        build_row(plate, plate, targets.goal_amounts(section)[plate], breakdown_realized(section).fetch(plate, 0), cut: { plate: })
      end
    end

    def breakdown_rows(section)
      @breakdown_rows ||= {}
      @breakdown_rows[section] ||= breakdown_keys(section).map { |key| breakdown_row(section, key) }.sort_by { |row| [-row.realized_cents, row.label] }
    end

    def gauge_rows(section)
      breakdown_rows(section).select(&:goal?)
    end

    def breakdown_extra_row(section)
      config = BREAKDOWNS.fetch(section)
      realized = breakdown_realized(section).fetch('', 0)
      return if config[:extra_label].nil? || realized.zero?

      build_row("#{section}_none", I18n.t(config[:extra_label]), nil, realized, cut: ({ config[:cut] => config[:extra_cut] } if config[:extra_cut]),
                                                                                week_realized_cents: (breakdown_week_realized(section).fetch('', 0) if week))
    end

    def chart_data
      expected = expected_by_day
      series = [{ name: I18n.t('dashboards.goals.realized_accumulated'), data: realized_by_day }]
      series << { name: I18n.t('dashboards.goals.expected_accumulated'), data: expected } if expected
      series
    end

    def sorted_vehicle_rows(column, direction, section: :vehicles)
      column = SORT_VALUES.key?(column.to_s) ? column.to_s : DEFAULT_SORT
      sorted = vehicle_rows(section).sort_by { |row| [SORT_VALUES.fetch(column).call(row), row.key] }
      direction = column == DEFAULT_SORT && direction.blank? ? 'desc' : direction.to_s

      direction == 'desc' ? sorted.reverse : sorted
    end

    def third_party_row(section = :vehicles)
      return unless vehicle_ownership&.known?

      build_row(THIRD_PARTY_KEY, I18n.t('own_fleets.third_party'), nil, unlisted_realized(section).fetch(:third_party, {}).values.sum)
    end

    def vehicle_extra_rows(section = :vehicles)
      [third_party_row(section), unlisted_row(section, :international, INTERNATIONAL_KEY),
       unlisted_row(section, :without_goal_row, WITHOUT_GOAL_ROW_KEY), unlisted_row(section, :without_plate, WITHOUT_PLATE_KEY)].compact
    end

    def undistributed_goal_cents
      return unless company.goal? && vehicle_goals_cents.positive?

      [company.goal_cents - vehicle_goals_cents, 0].max
    end

    def vehicle_goals_cents
      targets.goal_amounts(:vehicles).values.sum
    end

    def daily_goal_cents
      return unless company.goal? && pace.business_days.any?

      (company.goal_cents.to_d / pace.business_days.size).round
    end

    def day_rows
      return [] unless company.goal?

      @day_rows ||= chart_days.reverse.map do |date|
        DayRow.new(date:, goal_cents: (daily_goal_cents if pace.business_days.include?(date)), realized_cents: daily_realized.fetch(date, 0),
                   in_progress: date == pace.reference_date)
      end
    end

    def days_hit_count
      day_rows.count(&:hit?)
    end

    def days_closed_count
      day_rows.count { |row| %i[hit missed].include?(row.status) }
    end

    def required_daily_cents
      return unless company.goal? && !pace.closed?
      return company.missing_cents if pace.remaining_business_days.zero?

      (company.missing_cents.to_d / pace.remaining_business_days).ceil
    end

    private

    attr_reader :documents, :targets, :vehicle_ownership

    delegate :goals, to: :targets

    def build_row(key, label, goal_cents, realized_cents, **)
      Row.new(key:, label:, goal_cents:, realized_cents:, projected_cents: pace.project(realized_cents), **)
    end

    def unlisted_row(section, kind, key)
      billed = unlisted_realized(section).fetch(kind, {})
      return if billed.empty?

      build_row(key, I18n.t(kind, scope: 'dashboards.goals.unlisted'), nil, billed.values.sum, plates: billed.keys.compact_blank.sort)
    end

    def unlisted_realized(section)
      @unlisted_realized ||= {}
      @unlisted_realized[section] ||= breakdown_realized(section).except(*targets.options(section).keys).reject { |_plate, cents| cents.zero? }
        .group_by { |plate, _cents| unlisted_kind(plate) }.transform_values(&:to_h)
    end

    def unlisted_kind(plate)
      return :without_plate if plate.blank?
      return :international if OwnFleet::INTERNATIONAL_BILLING_PLATES.include?(plate)

      vehicle_ownership&.third_party?(plate) ? :third_party : :without_goal_row
    end

    def breakdown_keys(section)
      options = breakdown_options(section)
      return options.keys if BREAKDOWNS.fetch(section)[:list_all]

      options.keys.select { |key| targets.goal_amounts(section).key?(key) || breakdown_realized(section).fetch(key, 0).positive? }
    end

    def breakdown_options(section)
      @breakdown_options ||= {}
      @breakdown_options[section] ||= targets.options(section).merge(inactive_options(section))
    end

    def inactive_options(section)
      @inactive_options ||= {}
      @inactive_options[section] ||= targets.inactive_options(section, breakdown_realized(section).select { |_key, cents| cents.positive? }.keys)
    end

    def breakdown_row(section, key)
      cut = BREAKDOWNS.fetch(section)[:cut]
      build_row(key, breakdown_options(section).fetch(key), targets.goal_amounts(section)[key], breakdown_realized(section).fetch(key, 0),
                cut: ({ cut => key.to_i } if cut), inactive: inactive_options(section).key?(key), **breakdown_week(section, key))
    end

    def breakdown_week(section, key)
      return {} unless week

      target_type = RevenueGoal::Targets::SECTIONS.fetch(section)
      { week_goal_cents: week.goal_cents(target_type, key), week_realized_cents: breakdown_week_realized(section).fetch(key, 0),
        week_months_without_goal: week.months_without_goal(target_type, key) }
    end

    def breakdown_realized(section)
      @breakdown_realized ||= {}
      @breakdown_realized[section] ||= targets.billing(section, issued(pace.period))
    end

    def breakdown_week_realized(section)
      @breakdown_week_realized ||= {}
      @breakdown_week_realized[section] ||= targets.billing(section, issued(week.period))
    end

    def issued(period)
      documents.active.not_canceled.where(issued_at: period.first.beginning_of_day..period.last.end_of_day)
    end

    def week_realized_by_plate
      @week_realized_by_plate ||= Atua::TransportDocument.split_billing_by(issued(week.period), :plate)
    end

    def chart_days
      pace.period.select { |date| date <= pace.reference_date }
    end

    def daily_realized
      @daily_realized ||= issued(pace.period).group_by_day(:issued_at, range: pace.period).sum(:freight_cents)
    end

    def realized_by_day
      total = 0

      chart_days.to_h { |date| [I18n.l(date, format: :chart_week), Money.from_cents(total += daily_realized.fetch(date, 0)).to_f] }
    end

    def expected_by_day
      return unless company.goal? && pace.business_days.any?

      elapsed = 0
      pace.period.to_h do |date|
        elapsed += 1 if pace.business_days.include?(date)
        [I18n.l(date, format: :chart_week), Money.from_cents((company.goal_cents.to_d * elapsed / pace.business_days.size).round).to_f]
      end
    end

    def company_goal
      goals.find(&:company?)
    end

    def realized_by_plate
      @realized_by_plate ||= Atua::TransportDocument.split_billing_by(issued(pace.period), :plate).transform_keys(&:to_s)
    end
  end
end
