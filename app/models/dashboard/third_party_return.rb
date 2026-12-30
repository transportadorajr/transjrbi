module Dashboard
  class ThirdPartyReturn
    CUSTOMER_GROUP_NAMES = FreightExpenses::CalculateThirdPartyFreightCommand::CUSTOMER_GROUP_NAMES
    DEFAULT_SORT = 'profit'.freeze
    COSTS = %i[paid icms employer_inss anticipation].freeze
    SORT_VALUES = {
      'plate' => ->(row) { row.plate.to_s },
      'documents_count' => ->(row) { row.documents_count },
      'gross' => ->(row) { row.gross.cents },
      'paid' => ->(row) { row.paid.cents },
      'icms' => ->(row) { row.icms.cents },
      'employer_inss' => ->(row) { row.employer_inss.cents },
      'anticipation' => ->(row) { row.anticipation.cents },
      'profit' => ->(row) { row.profit.cents },
      'margin' => ->(row) { row.margin || BigDecimal('-Infinity') },
    }.freeze

    Document = Data.define(:id, :number, :issued_at, :plate, :driver_name, :freight_cents, :paid_cents, :icms_guide_cents, :pending_icms_cents,
                           :employer_inss_cents, :anticipation_cents, :complemented_transport_document_id, :vehicle_ownership) do
      def gross
        Money.from_cents(freight_cents.to_i)
      end

      def paid
        Money.from_cents(paid_cents.to_i)
      end

      def icms
        Money.from_cents(icms_guide_cents.to_i) + pending_icms
      end

      def pending_icms
        Money.from_cents(pending_icms_cents.to_i)
      end

      def employer_inss
        Money.from_cents(employer_inss_cents.to_i)
      end

      def anticipation
        Money.from_cents(anticipation_cents.to_i)
      end

      def profit
        COSTS.reduce(gross) { |balance, cost| balance - public_send(cost) }
      end

      def pending?
        complemented_transport_document_id.nil? && paid_cents.to_i.zero?
      end

      def missing_guide?
        pending_icms.positive?
      end
    end

    Row = Data.define(:plate, :driver_names, :documents_count, :gross, :paid, :icms, :pending_icms, :employer_inss, :anticipation, :profit, :margin,
                      :pending_count)

    def initialize(documents, customer_groups:, vehicle_ownership:, period:)
      @documents = documents
      @customer_groups = customer_groups
      @vehicle_ownership = vehicle_ownership
      @period = period
    end

    attr_reader :period

    delegate :empty?, to: :third_party_documents

    def ownership_known?
      vehicle_ownership.known? || fetched_documents.any? { |document| document.vehicle_ownership.present? }
    end

    def total
      @total ||= build_row(nil, third_party_documents)
    end

    def rows
      @rows ||= third_party_documents.group_by(&:plate).map { |plate, grouped| build_row(plate, grouped) }
    end

    def sorted_rows(column, direction)
      sorted_column = SORT_VALUES.key?(column.to_s) ? column.to_s : DEFAULT_SORT
      sorted_direction = SORT_VALUES.key?(column.to_s) ? direction.to_s : 'desc'
      sorted = rows.sort_by { |row| [SORT_VALUES.fetch(sorted_column).call(row), row.plate.to_s] }

      sorted_direction == 'desc' ? sorted.reverse : sorted
    end

    def documents_list
      @documents_list ||= third_party_documents.sort_by { |document| [document.issued_at, document.number.to_s] }.reverse
    end

    def missing_guide_documents
      documents_list.select(&:missing_guide?)
    end

    private

    attr_reader :documents, :customer_groups, :vehicle_ownership

    def third_party_documents
      @third_party_documents ||= fetched_documents.select { |document| vehicle_ownership.third_party?(document.plate, document.vehicle_ownership) }
    end

    def fetched_documents
      @fetched_documents ||= documents.active.not_canceled.by_period(period.first, period.last)
        .joins(:taker).where(atua_customers: { customer_group_id: customer_groups.select(:id) })
        .pluck(:id, :number, :issued_at, :plate, :driver_name, :freight_cents, expense_cents(:third_party_freight),
               Atua::TransportDocument.advance_icms_guide_total, expense_cents(:advance_icms), expense_cents(:employer_inss),
               expense_cents(:anticipation), :complemented_transport_document_id, :vehicle_ownership)
        .map { |id, number, issued_at, plate, *values| Document.new(id, number, issued_at, Atua::TransportDocument.normalize_plate(plate), *values) }
    end

    def expense_cents(kind)
      expenses = FreightExpense.arel_table

      Arel::Nodes::Grouping.new(
        FreightExpense.by_kind(kind).where(expenses[:transport_document_id].eq(Atua::TransportDocument.arel_table[:id]))
          .select(Arel::Nodes::NamedFunction.new('COALESCE', [expenses[:amount_cents].sum, Arel::Nodes.build_quoted(0)])).arel,
      )
    end

    def build_row(plate, grouped)
      amounts = [:gross, :pending_icms, :profit, *COSTS].index_with { |amount| grouped.sum(Money.from_cents(0), &amount) }

      Row.new(plate:, driver_names: grouped.filter_map { |document| document.driver_name.to_s.squish.presence }.uniq.sort,
              documents_count: grouped.size, margin: margin_of(amounts[:profit], amounts[:gross]), pending_count: grouped.count(&:pending?), **amounts)
    end

    def margin_of(profit, gross)
      (profit.cents.to_d * 100 / gross.cents).round(1) if gross.positive?
    end
  end
end
