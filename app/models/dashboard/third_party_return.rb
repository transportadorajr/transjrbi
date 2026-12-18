module Dashboard
  class ThirdPartyReturn
    CUSTOMER_GROUP_NAMES = FreightExpenses::CalculateThirdPartyFreightCommand::CUSTOMER_GROUP_NAMES
    DEFAULT_SORT = 'profit'.freeze
    SORT_VALUES = {
      'plate' => ->(row) { row.plate.to_s },
      'documents_count' => ->(row) { row.documents_count },
      'gross' => ->(row) { row.gross.cents },
      'paid' => ->(row) { row.paid.cents },
      'profit' => ->(row) { row.profit.cents },
      'margin' => ->(row) { row.margin || BigDecimal('-Infinity') },
    }.freeze

    Document = Data.define(:id, :number, :issued_at, :plate, :driver_name, :freight_cents, :paid_cents, :complemented_transport_document_id,
                           :vehicle_ownership) do
      def gross
        Money.from_cents(freight_cents.to_i)
      end

      def paid
        Money.from_cents(paid_cents.to_i)
      end

      def profit
        gross - paid
      end

      def pending?
        complemented_transport_document_id.nil? && paid_cents.to_i.zero?
      end
    end

    Row = Data.define(:plate, :driver_names, :documents_count, :gross, :paid, :profit, :margin, :pending_count)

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

    private

    attr_reader :documents, :customer_groups, :vehicle_ownership

    def third_party_documents
      @third_party_documents ||= fetched_documents.select { |document| vehicle_ownership.third_party?(document.plate, document.vehicle_ownership) }
    end

    def fetched_documents
      @fetched_documents ||= documents.active.not_canceled.by_period(period.first, period.last)
        .joins(:taker).where(atua_customers: { customer_group_id: customer_groups.select(:id) })
        .pluck(:id, :number, :issued_at, :plate, :driver_name, :freight_cents, paid_cents, :complemented_transport_document_id, :vehicle_ownership)
        .map { |id, number, issued_at, plate, *values| Document.new(id, number, issued_at, Atua::TransportDocument.normalize_plate(plate), *values) }
    end

    def paid_cents
      expenses = FreightExpense.arel_table

      Arel::Nodes::Grouping.new(
        FreightExpense.third_party_freight.where(expenses[:transport_document_id].eq(Atua::TransportDocument.arel_table[:id]))
          .select(Arel::Nodes::NamedFunction.new('COALESCE', [expenses[:amount_cents].sum, Arel::Nodes.build_quoted(0)])).arel,
      )
    end

    def build_row(plate, grouped)
      gross = Money.from_cents(grouped.sum { |document| document.freight_cents.to_i })
      paid = Money.from_cents(grouped.sum { |document| document.paid_cents.to_i })
      profit = gross - paid

      Row.new(plate:, driver_names: grouped.filter_map { |document| document.driver_name.to_s.squish.presence }.uniq.sort,
              documents_count: grouped.size, gross:, paid:, profit:, margin: margin_of(profit, gross),
              pending_count: grouped.count(&:pending?))
    end

    def margin_of(profit, gross)
      (profit.cents.to_d * 100 / gross.cents).round(1) if gross.positive?
    end
  end
end
