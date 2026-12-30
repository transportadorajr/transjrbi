module Dashboard
  class Freight
    DIMENSIONS = %w[customer_group product_group product_subgroup vehicle driver origin macro_region].freeze
    DEFAULT_DIMENSION = 'customer_group'.freeze
    FREIGHT_LIST_DIMENSIONS = %w[vehicle driver customer_group].freeze
    HISTORY_MONTHS = 6
    HISTORY_WEEKS = 5
    WEEK_START = :sunday
    MONTH_FORMAT = '%Y-%m'.freeze
    WEEK_FORMAT = '%Y-%m-%d'.freeze
    RANKING_LIMIT = 15
    FOZ_ORIGIN_KEYS = ['FOZ DO IGUACU|PR|export', 'FOZ DO IGUACU|PR|national'].freeze
    TOTAL_KEY = 'total'.freeze
    THIRD_PARTY_KEY = 'third_party'.freeze
    ABBREVIATED_DIMENSIONS = %w[driver customer_group].freeze
    PER_KM_RANKING_DIMENSIONS = %w[customer_group macro_region].freeze
    COMPARISON_FEATURE = :freight_month_comparison
    COMPARISON_DIMENSIONS = %w[customer_group].freeze
    NAME_CODE_PREFIX = /\A(\d+[\s-]+)+/
    NAME_PARTICLES = %w[DA DAS DE DO DOS E].freeze
    COMPANY_SUFFIX = %r{\A(LTDA|S/?A|S\.A|EIRELI|ME|EPP|SPE)\.?\z}i
    CHART_EXCLUDED_LABELS = { 'vehicle' => OwnFleet::INTERNATIONAL_BILLING_PLATES, 'driver' => ['JECI FERREIRA DE SOUZA JUNIOR'] }.freeze
    CHART_RENAMED_DRIVERS = { 'JECI FERREIRA DE SOUZA' => 'dashboards.freight.without_admission' }.freeze
    COLUMNS = %i[id manifest_code issued_at loaded_km empty_km freight_cents freight_expenses_cents expenses_cents
                 toll_cents undiscounted_toll_cents plate driver_code driver_name customer_group_id product_group_id product_subgroup_id origin_city
                 origin_state origin_macro_region_id export_origin document_kind fleet_amount_cents international_plate international_driver_code
                 international_driver_name issue_kind vehicle_ownership].freeze
    SPLIT_MONEY_COLUMNS = %i[freight_expenses_cents expenses_cents toll_cents undiscounted_toll_cents].freeze
    ENTRY_ATTRIBUTES = %i[document_ids manifest_code weight loaded_km empty_km freight_cents freight_expenses_cents expenses_cents toll_cents
                          undiscounted_toll_cents plate driver_code driver_name customer_group_id product_group_id product_subgroup_id origin_city origin_state
                          origin_macro_region_id export_origin document_kind issue_kind vehicle_ownership].freeze

    Fact = Data.define(*COLUMNS) do
      def trip?
        manifest_code.present?
      end

      def split?
        !fleet_amount_cents.nil?
      end
    end

    Entry = Data.define(*ENTRY_ATTRIBUTES) do
      def trip?
        manifest_code.present?
      end

      def measured?
        trip? && loaded_km.positive?
      end

      def empty_measured?
        trip? && !empty_km.nil?
      end

      def awaiting_manifest?
        !trip? && !value_complement? && document_kind == Atua::MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'] && plate.present? &&
          OwnFleet::INTERNATIONAL_BILLING_PLATES.exclude?(plate)
      end

      def value_complement?
        issue_kind == Atua::TransportDocument::VALUE_COMPLEMENT
      end

      def net_cents
        freight_cents - freight_expenses_cents - expenses_cents - toll_cents
      end
    end

    IssuedFact = Data.define(:issued_on, :freight_cents, :net_cents)
    HistoryRow = Data.define(:period, :label, :gross, :net)

    Row = Data.define(:key, :label, :trips_count, :loaded_km, :empty_km, :empty_share, :gross, :freight_expenses, :expenses, :toll, :undiscounted_toll, :net, :gross_per_km,
                      :net_per_km, :share, :previous_gross, :awaiting_manifest, :empty_base_km, :empty_unmeasured_trips, :empty_unmeasured_km) do
      extend ActiveModel::Naming

      def initialize(empty_base_km: nil, empty_unmeasured_trips: 0, empty_unmeasured_km: BigDecimal('0'), **)
        super
      end

      def empty_excluded?
        empty_unmeasured_trips.positive?
      end

      def toll_total
        toll + undiscounted_toll
      end

      def awaiting_manifest?
        awaiting_manifest && empty_share.nil?
      end

      def variation
        return if previous_gross.nil? || previous_gross.zero?

        ((gross - previous_gross).cents.to_d * 100 / previous_gross.cents).round(1)
      end

      def confirmation_name
        label
      end
    end

    SORT_VALUES = {
      'label' => ->(row) { I18n.transliterate(row.label).downcase },
      'gross' => ->(row) { row.gross.cents },
      'net' => ->(row) { row.net.cents },
      'previous_gross' => ->(row) { row.previous_gross&.cents || 0 },
      'variation' => ->(row) { row.variation || Float::INFINITY },
    }.freeze

    FREIGHT_SORT_VALUES = {
      'issued_at' => ->(line) { line.issued_at&.to_i },
      'gross' => ->(line) { line.freight_cents },
      'net' => ->(line) { line.net_cents },
      'gross_per_km' => ->(line) { line.gross_per_km&.cents },
      'net_per_km' => ->(line) { line.net_per_km&.cents },
    }.freeze

    attr_reader :dimension, :period, :today

    class << self
      def sanitize_dimension(dimension)
        DIMENSIONS.include?(dimension.to_s) ? dimension.to_s : DEFAULT_DIMENSION
      end

      def comparison_enabled?(tenant)
        Flipper.enabled?(COMPARISON_FEATURE, tenant)
      end
    end

    def initialize(documents, manifests:, dimension:, period:, vehicle_ownership: nil, comparison: false, today: Date.current)
      @documents = documents
      @manifests = manifests
      @dimension = self.class.sanitize_dimension(dimension)
      @period = period
      @vehicle_ownership = vehicle_ownership
      @comparison = comparison
      @today = today
    end

    delegate :empty?, to: :entries
    delegate :gross, :net, to: :total

    def total
      @total ||= build_row(TOTAL_KEY, I18n.t('dashboards.freight.total'), entries, (previous_entries.sum(&:freight_cents) if comparison?))
    end

    def rows
      @rows ||= comparison? ? current_rows + lost_rows : current_rows
    end

    def comparison?
      @comparison && COMPARISON_DIMENSIONS.include?(dimension)
    end

    def comparison_unit
      @comparison_unit ||= if week_period?
                             :week
                           elsif month_period?
                             :month
                           else
                             :period
                           end
    end

    def in_progress?
      period.cover?(today) && period.last > today
    end

    def compared_period
      @compared_period ||= in_progress? ? period.first..today : period
    end

    def previous_period
      case comparison_unit
      when :week then compared_period.first.weeks_ago(1)..compared_period.last.weeks_ago(1)
      when :month then previous_month_period
      else (period.first - period_length)..(compared_period.last - period_length)
      end
    end

    def per_km_base
      @per_km_base ||= begin
        measured, excluded = entries.partition(&:measured?)

        PerKmBase.new(gross: Money.from_cents(measured.sum(&:freight_cents)), net: Money.from_cents(measured.sum(&:net_cents)),
                      loaded_km: measured.sum(BigDecimal('0'), &:loaded_km).round(2), excluded_count: excluded.flat_map(&:document_ids).uniq.size,
                      excluded_gross: Money.from_cents(excluded.sum(&:freight_cents)), excluded_net: Money.from_cents(excluded.sum(&:net_cents)))
      end
    end

    def sorted_rows(column, direction)
      return rows unless SORT_VALUES.key?(column.to_s)

      sorted = rows.sort_by { |row| [SORT_VALUES.fetch(column.to_s).call(row), row.key] }

      direction.to_s == 'desc' ? sorted.reverse : sorted
    end

    def row_for(key)
      return total if key == TOTAL_KEY

      rows.find { |row| row.key == key.to_s }
    end

    def lists_freights?(key)
      !key.nil? && FREIGHT_LIST_DIMENSIONS.include?(dimension) && key != TOTAL_KEY
    end

    def ungrouped_takers_for(row)
      dimension == 'customer_group' && row.key == row_key(nil) ? ungrouped_takers : []
    end

    def freights_for(key)
      documents.where(id: entries.select { |entry| row_key(key_for(entry)) == key.to_s }.flat_map(&:document_ids))
        .with_freight_totals
        .order(table[:issued_at].asc.nulls_last, id: :asc)
    end

    def freight_lines_for(key, column = nil, direction = nil)
      freight_lines(freights_for(key), period_facts, column, direction, split_amounts_for(key))
    end

    def history_freight_lines(range, column = nil, direction = nil)
      facts = all_facts(range)

      freight_lines(history_freights(range), facts, column, direction, split_line_amounts(facts))
    end

    def ranking_rows
      @ranking_rows ||= charted_rows.map { |row| row.with(label: chart_label(row)) }
    end

    def ranking_data
      labels = ranking_labels

      [
        { name: I18n.t('dashboards.freight.gross'), data: ranking_rows.zip(labels).to_h { |row, label| [label, row.gross.to_f] } },
        { name: I18n.t('dashboards.freight.net'), data: ranking_rows.zip(labels).to_h { |row, label| [label, row.net.to_f] } },
      ]
    end

    def comparison_ranking_data
      labels = ranking_rows.zip(ranking_labels).map { |row, label| comparison_label(row, label) }

      [
        { name: I18n.t(comparison_unit, scope: 'dashboards.freight.current_period'), data: ranking_rows.zip(labels).to_h { |row, label| [label, row.gross.to_f] } },
        { name: I18n.t(comparison_unit, scope: 'dashboards.freight.previous_period'), data: ranking_rows.zip(labels).to_h { |row, label| [label, row.previous_gross.to_f] } },
      ]
    end

    def per_km_ranking?
      PER_KM_RANKING_DIMENSIONS.include?(dimension)
    end

    def per_km_ranking_data(direction = 'desc')
      sign = direction.to_s == 'asc' ? 1 : -1
      measured = ranking_rows.zip(ranking_labels).select { |row, _| row.gross_per_km }.sort_by { |row, _| sign * row.gross_per_km.cents }

      [{ name: I18n.t('dashboards.freight.gross_per_km'), data: measured.to_h { |row, label| [label, row.gross_per_km.to_f] } }]
    end

    def history_period
      period.last.beginning_of_month.months_ago(HISTORY_MONTHS - 1)..period.last.end_of_month
    end

    def weekly_history_period
      period.last.beginning_of_week(WEEK_START).weeks_ago(HISTORY_WEEKS - 1)..period.last.end_of_week(WEEK_START)
    end

    def monthly_data
      history_data(history_months.index_with { |month| month_label(month) }, &:beginning_of_month)
    end

    def weekly_data
      history_data(history_weeks.index_with { |week| week_label(week) }) { |issued_on| issued_on.beginning_of_week(WEEK_START) }
    end

    def billed_months
      history_months.index_with { |month| issued_months.include?(month) }
    end

    def billed_weeks
      history_weeks.index_with { |week| issued_weeks.include?(week) }
    end

    def month_row(value)
      month = history_months.find { |candidate| candidate.strftime(MONTH_FORMAT) == value.to_s }
      return unless month && issued_months.include?(month)

      history_row(month..month.end_of_month, month_label(month))
    end

    def week_row(value)
      week = history_weeks.find { |candidate| candidate.strftime(WEEK_FORMAT) == value.to_s }
      return unless week && issued_weeks.include?(week)

      history_row(week..week.end_of_week(WEEK_START), week_label(week))
    end

    def history_freights(range)
      issued_documents(range)
        .with_freight_totals
        .order(table[:issued_at].asc.nulls_last, id: :asc)
    end

    private

    attr_reader :documents, :manifests

    def week_period?
      period.first == period.first.beginning_of_week(WEEK_START) && period.last == period.first.end_of_week(WEEK_START)
    end

    def month_period?
      period.first == period.first.beginning_of_month && period.last <= period.first.end_of_month
    end

    def previous_month_period
      last = compared_period.last
      last = last == last.end_of_month ? last.prev_month.end_of_month : last.prev_month

      period.first.prev_month..last
    end

    def period_length
      (period.last - period.first).to_i + 1
    end

    def issued_months
      @issued_months ||= history_facts.map { |fact| fact.issued_on.beginning_of_month }.uniq
    end

    def issued_weeks
      @issued_weeks ||= history_facts.map { |fact| fact.issued_on.beginning_of_week(WEEK_START) }.uniq
    end

    def month_label(month)
      I18n.l(month, format: :chart_month).capitalize
    end

    def week_label(week)
      I18n.l(week, format: :chart_week)
    end

    def history_facts
      @history_facts ||= issued_facts([history_period.first, weekly_history_period.first].min..[history_period.last, weekly_history_period.last].max)
    end

    def history_data(labels)
      grouped = history_facts.group_by { |fact| yield(fact.issued_on) }

      [
        { name: I18n.t('dashboards.freight.gross'), data: history_values(labels, grouped, &:freight_cents) },
        { name: I18n.t('dashboards.freight.net'), data: history_values(labels, grouped, &:net_cents) },
      ]
    end

    def history_row(range, label)
      facts = history_facts.select { |fact| range.cover?(fact.issued_on) }

      HistoryRow.new(period: range, label:, gross: Money.from_cents(facts.sum(&:freight_cents)), net: Money.from_cents(facts.sum(&:net_cents)))
    end

    def issued_documents(range = period)
      documents.active.not_canceled.by_period(range.first, range.last)
    end

    def issued_facts(range)
      issued_documents(range)
        .pluck(table[:issued_at], table[:freight_cents], Arel::Nodes::Grouping.new(Atua::TransportDocument.freight_expenses_total.arel),
               Atua::TransportDocument.expenses_with_complements,
               Atua::TransportDocument.discounted_toll)
        .map do |issued_at, freight_cents, freight_expenses_cents, expenses_cents, toll_cents|
          IssuedFact.new(issued_on: issued_at.to_date, freight_cents:, net_cents: freight_cents - freight_expenses_cents - expenses_cents - toll_cents)
        end
    end

    def entries
      @entries ||= entries_of(period_facts)
    end

    def ungrouped_takers
      @ungrouped_takers ||= documents.unscope(:order, :select).where(id: entries.select { |entry| entry.customer_group_id.nil? }.flat_map(&:document_ids))
        .where.not(taker_name: [nil, '']).group(:taker_name).order(table[:freight_cents].sum.desc, :taker_name).pluck(:taker_name)
    end

    def period_facts
      @period_facts ||= all_facts(period)
    end

    def freight_lines(transport_documents, facts, column, direction, split_amounts = {})
      distances = document_distances(facts)
      lines = transport_documents.map do |document|
        attributes = { loaded_km: distances[document.id] }.merge(split_amounts.fetch(document.id, {}))

        FreightLine.new(transport_document: document, **attributes)
      end

      sort_freight_lines(lines, column, direction)
    end

    def split_amounts_for(key)
      split_line_amounts(period_facts.select { |fact| row_key(key_for(fact)) == key.to_s })
    end

    def split_line_amounts(facts)
      facts.select(&:split?).group_by(&:id).transform_values do |document_facts|
        trips = document_facts.select(&:trip?)
        money = money_of(document_facts)
        measured = money_of(trips)

        { freight_cents: money[:freight_cents], net_cents: net_of(money),
          measured_freight_cents: measured[:freight_cents], measured_net_cents: net_of(measured),
          **({ loaded_km: nil } if trips.empty?) }
      end
    end

    def net_of(money)
      money[:freight_cents] - money[:freight_expenses_cents] - money[:expenses_cents] - money[:toll_cents]
    end

    def document_distances(facts)
      facts.select(&:trip?).group_by(&:manifest_code).values.each_with_object({}) do |trip_facts, distances|
        trip_km = trip_facts.first.loaded_km.to_d
        trip_cents = freight_of(trip_facts)

        trip_facts.each do |fact|
          weight = trip_cents.zero? ? BigDecimal('1') / trip_facts.size : fact.freight_cents.to_i.to_d / trip_cents
          distances[fact.id] = trip_km * weight
        end
      end
    end

    def sort_freight_lines(lines, column, direction)
      value = FREIGHT_SORT_VALUES[column.to_s]
      return lines unless value

      sign = direction.to_s == 'desc' ? -1 : 1
      valued, blank = lines.each_with_index.partition { |line, _index| value.call(line) }

      valued.sort_by { |line, index| [sign * value.call(line), index] }.map(&:first) + blank.map(&:first)
    end

    def previous_entries
      @previous_entries ||= comparison? ? entries_of(all_facts(previous_period)) : []
    end

    def entries_of(facts)
      trips, documents_off_trip = facts.partition(&:trip?)

      documents_off_trip.map { |fact| document_entry(fact) } +
        trips.group_by(&:manifest_code).values.flat_map { |trip_facts| trip_entries(trip_facts) }
    end

    def current_rows
      @current_rows ||= entries.group_by { |entry| key_for(entry) }
        .map { |key, grouped| build_row(row_key(key), label_for(key, grouped), grouped, previous_cents_for(key)) }
        .sort_by { |row| [-row.gross.cents, row.label] }
    end

    def lost_rows
      current_keys = current_rows.map(&:key)

      previous_entries.group_by { |entry| key_for(entry) }
        .reject { |key, _| current_keys.include?(row_key(key)) }
        .map { |key, grouped| build_row(row_key(key), label_for(key, grouped), [], previous_cents_for(key)) }
        .sort_by { |row| [-row.previous_gross.cents, row.label] }
    end

    def previous_cents_for(key)
      previous_cents_by_key.fetch(row_key(key), 0) if comparison?
    end

    def previous_cents_by_key
      @previous_cents_by_key ||= previous_entries.group_by { |entry| row_key(key_for(entry)) }.transform_values { |grouped| grouped.sum(&:freight_cents) }
    end

    def comparison_label(row, label)
      variation = row.variation
      return I18n.t('dashboards.freight.comparison_label.new', label:) unless variation

      I18n.t('dashboards.freight.comparison_label.variation', label:, variation: signed_percentage(variation))
    end

    def signed_percentage(value)
      formatted = ActiveSupport::NumberHelper.number_to_percentage(value, precision: 1, locale: I18n.locale)

      value.positive? ? "+#{formatted}" : formatted
    end

    def row_key(key)
      Array(key).join('|')
    end

    def charted_rows
      eligible = current_rows.reject { |row| chart_excluded?(row) }

      eligible.first(RANKING_LIMIT) + eligible.drop(RANKING_LIMIT).select { |row| foz_origin_row?(row) }
    end

    def foz_origin_row?(row)
      dimension == 'origin' && FOZ_ORIGIN_KEYS.include?(row.key)
    end

    def chart_excluded?(row)
      CHART_EXCLUDED_LABELS.fetch(dimension, []).intersect?(chart_names(row))
    end

    def chart_label(row)
      renamed = CHART_RENAMED_DRIVERS.values_at(*chart_names(row)).compact.first if dimension == 'driver'

      renamed ? I18n.t(renamed) : row.label
    end

    def chart_names(row)
      [normalized(row.label), *document_driver_names.fetch(row.key, [])]
    end

    def document_driver_names
      @document_driver_names ||= entries.group_by { |entry| row_key(entry.driver_code) }
        .transform_values { |grouped| grouped.filter_map { |entry| normalized(entry.driver_name).presence }.uniq }
    end

    def normalized(value)
      value.to_s.squish.upcase
    end

    def document_entry(fact)
      Entry.new(document_ids: [fact.id], manifest_code: nil, weight: BigDecimal('0'), loaded_km: BigDecimal('0'), empty_km: nil,
                **money_of([fact]),
                **attributes_of(fact))
    end

    def trip_entries(trip_facts)
      trip = trip_facts.first

      slices_of(trip_facts).map do |slice, weight|
        Entry.new(document_ids: slice.map(&:id), manifest_code: trip.manifest_code, weight:, loaded_km: trip.loaded_km.to_d * weight,
                  empty_km: trip.empty_km&.to_d&.*(weight), **money_of(slice), **attributes_of(slice.first))
      end
    end

    def attributes_of(fact)
      {
        plate: fact.plate, driver_code: fact.driver_code, driver_name: fact.driver_name, customer_group_id: fact.customer_group_id,
        product_group_id: fact.product_group_id, product_subgroup_id: fact.product_subgroup_id, origin_city: fact.origin_city,
        origin_state: fact.origin_state, origin_macro_region_id: fact.origin_macro_region_id, export_origin: fact.export_origin,
        document_kind: fact.document_kind, issue_kind: fact.issue_kind, vehicle_ownership: fact.vehicle_ownership
      }
    end

    def slices_of(trip_facts)
      slices = trip_facts.group_by { |fact| key_for(fact) }.values
      trip_cents = freight_of(trip_facts)

      slices.index_with { |slice| trip_cents.zero? ? BigDecimal('1') / slices.size : freight_of(slice).to_d / trip_cents }
    end

    def money_of(facts)
      {
        freight_cents: freight_of(facts),
        freight_expenses_cents: facts.sum { |fact| fact.freight_expenses_cents.to_i },
        expenses_cents: facts.sum { |fact| fact.expenses_cents.to_i },
        toll_cents: facts.sum { |fact| fact.toll_cents.to_i },
        undiscounted_toll_cents: facts.sum { |fact| fact.undiscounted_toll_cents.to_i },
      }
    end

    def freight_of(facts)
      facts.sum { |fact| fact.freight_cents.to_i }
    end

    def all_facts(range)
      issued_documents(range)
        .left_joins(:taker, :product_group, :freight_split)
        .joins(first_trip_join)
        .pluck(*fact_columns)
        .flat_map { |values| split_fact(Fact.new(*values)) }
    end

    def split_fact(fact)
      return [fact] unless fact.split?

      ratio = fact.fleet_amount_cents.to_d / fact.freight_cents
      fleet = fact.with(freight_cents: fact.fleet_amount_cents,
                        **SPLIT_MONEY_COLUMNS.index_with { |column| (fact.public_send(column).to_i * ratio).round(0, BigDecimal::ROUND_HALF_UP).to_i })
      international = fact.with(manifest_code: nil, loaded_km: nil, empty_km: nil, plate: fact.international_plate,
                                driver_code: fact.international_driver_code, driver_name: fact.international_driver_name, vehicle_ownership: nil,
                                freight_cents: fact.freight_cents - fleet.freight_cents,
                                **SPLIT_MONEY_COLUMNS.index_with { |column| fact.public_send(column).to_i - fleet.public_send(column) })

      [fleet, international]
    end

    def fact_columns
      [
        table[:id],
        Arel.sql('first_trips.manifest_code'),
        table[:issued_at],
        Arel.sql('first_trips.loaded_km'),
        Arel.sql('first_trips.empty_km'),
        table[:freight_cents],
        Arel::Nodes::Grouping.new(Atua::TransportDocument.freight_expenses_total.arel),
        Atua::TransportDocument.expenses_with_complements,
        Atua::TransportDocument.discounted_toll,
        Atua::TransportDocument.undiscounted_toll,
        table[:plate],
        table[:driver_code],
        table[:driver_name],
        Atua::Customer.arel_table[:customer_group_id],
        ProductGroup.arel_table[:parent_id],
        table[:product_group_id],
        table[:origin_city],
        table[:origin_state],
        table[:origin_macro_region_id],
        Atua::TransportDocument.export_origin,
        table[:document_kind],
        FreightSplit.arel_table[:fleet_amount_cents],
        FreightSplit.arel_table[:international_plate],
        FreightSplit.arel_table[:international_driver_code],
        FreightSplit.arel_table[:international_driver_name],
        table[:issue_kind],
        table[:vehicle_ownership],
      ]
    end

    def first_trip_join
      <<~SQL.squish
        LEFT JOIN LATERAL (
          SELECT atua_manifests.code AS manifest_code,
                 (#{Atua::Manifest.loaded_km_sql}) AS loaded_km,
                 (#{Atua::Manifest.empty_km_sql}) AS empty_km
          FROM atua_manifest_documents
          INNER JOIN atua_manifests ON atua_manifests.tenant_id = atua_manifest_documents.tenant_id
            AND atua_manifests.code = atua_manifest_documents.manifest_code
          WHERE atua_manifest_documents.tenant_id = #{table.name}.tenant_id
            AND atua_manifest_documents.transport_document_number = #{table.name}.number
            AND atua_manifest_documents.transport_document_series = #{table.name}.series
            AND atua_manifest_documents.branch_name = #{table.name}.branch_name
            AND atua_manifest_documents.removed_from_atua_at IS NULL
            AND atua_manifests.id IN (#{manifests.trips.select(:id).to_sql})
          ORDER BY atua_manifests.plate IS DISTINCT FROM #{table.name}.plate, #{Atua::Manifest.trip_at.to_sql}, atua_manifests.code
          LIMIT 1
        ) first_trips ON TRUE
      SQL
    end

    def build_row(key, label, grouped, previous_cents = nil)
      measured = grouped.select(&:measured?)
      measured_km = measured.sum(BigDecimal('0'), &:loaded_km)
      gross_cents = grouped.sum(&:freight_cents)
      freight_expenses_cents = grouped.sum(&:freight_expenses_cents)
      expenses_cents = grouped.sum(&:expenses_cents)
      toll_cents = grouped.sum(&:toll_cents)
      loaded_km = grouped.sum(BigDecimal('0'), &:loaded_km)
      empty_measured = grouped.select { |entry| entry.empty_measured? && !third_party?(entry) }
      empty_km = empty_measured.sum(BigDecimal('0'), &:empty_km) if empty_measured.any?
      empty_base_km = empty_measured.sum(BigDecimal('0'), &:loaded_km)
      empty_unmeasured = measured.reject { |entry| entry.empty_measured? || third_party?(entry) }

      Row.new(
        key:,
        label:,
        trips_count: grouped.sum(BigDecimal('0'), &:weight).round(2),
        loaded_km: loaded_km.round(2),
        empty_km: empty_km&.round(2),
        empty_share: empty_share_of(empty_km, empty_base_km),
        empty_base_km: (empty_base_km.round(2) if empty_km),
        empty_unmeasured_trips: empty_unmeasured.map(&:manifest_code).uniq.size,
        empty_unmeasured_km: empty_unmeasured.sum(BigDecimal('0'), &:loaded_km).round(2),
        gross: Money.from_cents(gross_cents),
        freight_expenses: Money.from_cents(freight_expenses_cents),
        expenses: Money.from_cents(expenses_cents),
        toll: Money.from_cents(toll_cents),
        undiscounted_toll: Money.from_cents(grouped.sum(&:undiscounted_toll_cents)),
        net: Money.from_cents(gross_cents - freight_expenses_cents - expenses_cents - toll_cents),
        gross_per_km: per_km(measured.sum(&:freight_cents), measured_km),
        net_per_km: per_km(measured.sum(&:net_cents), measured_km),
        share: share_of(gross_cents),
        previous_gross: previous_cents && Money.from_cents(previous_cents),
        awaiting_manifest: grouped.any?(&:awaiting_manifest?),
      )
    end

    def per_km(cents, distance)
      Money.from_cents((cents / distance).round(0, BigDecimal::ROUND_HALF_UP)) if distance.positive?
    end

    def empty_share_of(empty_km, loaded_km)
      (empty_km * 100 / (loaded_km + empty_km)).round(1) if empty_km && (loaded_km + empty_km).positive?
    end

    def share_of(cents)
      total_cents = entries.sum(&:freight_cents)
      return BigDecimal('0') if total_cents.zero?

      (cents.to_d * 100 / total_cents).round(1)
    end

    def key_for(entry)
      case dimension
      when 'vehicle' then vehicle_key(entry)
      when 'driver' then entry.driver_code
      when 'customer_group' then entry.customer_group_id
      when 'product_group' then entry.product_group_id
      when 'product_subgroup' then entry.product_subgroup_id
      when 'origin' then [entry.origin_city.presence, entry.origin_state.presence, *origin_operation(entry)]
      when 'macro_region' then entry.origin_macro_region_id
      end
    end

    def third_party?(entry)
      @vehicle_ownership&.third_party?(entry.plate, entry.vehicle_ownership) || false
    end

    def vehicle_key(entry)
      third_party?(entry) ? THIRD_PARTY_KEY : entry.plate.presence
    end

    def vehicle_label(key)
      key == THIRD_PARTY_KEY ? I18n.t('own_fleets.third_party') : key
    end

    def label_for(key, grouped)
      label = case dimension
              when 'vehicle' then vehicle_label(key)
              when 'driver' then driver_display_names[key].presence || grouped.filter_map { |entry| entry.driver_name.presence }.first
              when 'customer_group' then customer_group_names[key]
              when 'product_group', 'product_subgroup' then product_group_names[key]
              when 'origin' then origin_label(*key)
              when 'macro_region' then macro_region_names[key]
              end

      label.presence || I18n.t(dimension, scope: 'dashboards.freight.none')
    end

    def ranking_labels
      return ranking_rows.map(&:label) unless ABBREVIATED_DIMENSIONS.include?(dimension)

      abbreviated = ranking_rows.map { |row| ranking_label(row) }
      repeated = abbreviated.tally.select { |_, count| count > 1 }.keys

      ranking_rows.zip(abbreviated).map { |row, label| repeated.include?(label) ? row.label : label }
    end

    def ranking_label(row)
      named_customer_group?(row.label) || displayed_driver?(row) ? row.label : abbreviate(row.label)
    end

    def displayed_driver?(row)
      dimension == 'driver' && driver_display_names[row.key.to_i].present?
    end

    def driver_display_names
      @driver_display_names ||= Driver.where(tenant_id: documents.unscope(:order, :select).select(:tenant_id))
        .where(code: entries.filter_map(&:driver_code).uniq).pluck(:code, :display_name).to_h
    end

    def named_customer_group?(name)
      dimension == 'customer_group' && named_customer_groups.include?(name)
    end

    def named_customer_groups
      @named_customer_groups ||= CustomerGroup.with_terms.where(id: entries.filter_map(&:customer_group_id).uniq).pluck(:name)
    end

    def abbreviate(name)
      words = name.sub(NAME_CODE_PREFIX, '').split.grep_v(COMPANY_SUFFIX)
      return name if words.empty?
      return words.join(' ') if words.size <= 2

      initials = words[1...-1].reject { |word| NAME_PARTICLES.include?(word.upcase) }
        .map { |word| word.match?(/\A[[:alpha:]]/) ? "#{word[0]}." : word }

      [words.first, *initials, words.last].join(' ')
    end

    def origin_operation(entry)
      return unless Atua::MapTransportDocumentsCommand::REAL_ORIGIN.values_at(:origin_city, :origin_state) == [entry.origin_city, entry.origin_state]

      entry.export_origin ? 'export' : 'national'
    end

    def origin_label(city, state, operation = nil)
      return city if city.blank? || state.blank?
      return I18n.t('tax.city', city:, state:) if operation.nil?

      I18n.t('tax.city', city: I18n.t(operation, scope: 'dashboards.freight.foz_origin'), state:)
    end

    def customer_group_names
      @customer_group_names ||= CustomerGroup.where(id: (entries + previous_entries).filter_map(&:customer_group_id).uniq).pluck(:id, :name).to_h
    end

    def product_group_names
      @product_group_names ||= ProductGroup.where(id: entries.flat_map { |entry| [entry.product_group_id, entry.product_subgroup_id] }.compact.uniq)
        .pluck(:id, :name).to_h
    end

    def macro_region_names
      @macro_region_names ||= MacroRegion.where(id: entries.filter_map(&:origin_macro_region_id).uniq).pluck(:id, :name).to_h
    end

    def history_months
      first_month = history_period.first

      (0...HISTORY_MONTHS).map { |offset| first_month.months_since(offset) }
    end

    def history_weeks
      first_week = weekly_history_period.first

      (0...HISTORY_WEEKS).map { |offset| first_week.weeks_since(offset) }
    end

    def history_values(labels, grouped, &)
      labels.to_h { |start, label| [label, Money.from_cents(grouped.fetch(start, []).sum(&)).to_f] }
    end

    def first_trips
      Arel::Table.new(:first_trips)
    end

    def table
      Atua::TransportDocument.arel_table
    end
  end
end
