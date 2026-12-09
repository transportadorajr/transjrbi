module Dashboard
  class FreightSplitSummary
    TOTALS = [
      Arel.sql('COUNT(freight_splits.id)'),
      Arel.sql('COALESCE(SUM(freight_splits.weight_tons), 0)'),
      Arel.sql('COALESCE(SUM(freight_splits.fleet_amount_cents), 0)'),
      Arel.sql('COALESCE(SUM(freight_splits.international_amount_cents), 0)'),
    ].freeze

    Row = Data.define(:month, :documents_count, :weight_tons, :fleet_cents, :international_cents) do
      extend ActiveModel::Naming

      def confirmation_name
        I18n.l(month, format: :month_year)
      end

      def fleet
        Money.from_cents(fleet_cents)
      end

      def international
        Money.from_cents(international_cents)
      end

      def freight
        Money.from_cents(fleet_cents + international_cents)
      end
    end

    def initialize(splits)
      @splits = splits
    end

    def month_rows
      @month_rows ||= joined_splits.group(month_sql).order(month_sql.desc).pluck(month_sql, *TOTALS)
        .map { |month, *totals| build_row(month.to_date, totals) }
    end

    def totals
      @totals ||= build_row(nil, joined_splits.pick(*TOTALS))
    end

    def documents
      joined_splits.preload(transport_document: :driver)
    end

    private

    attr_reader :splits

    def joined_splits
      splits.joins(:transport_document)
    end

    def month_sql
      Arel::Nodes::NamedFunction.new('DATE_TRUNC', [Arel::Nodes.build_quoted('month'), Arel.sql(Atua::TransportDocument.issued_on_sql)])
    end

    def build_row(month, (documents_count, weight_tons, fleet_cents, international_cents))
      Row.new(month:, documents_count: documents_count.to_i, weight_tons: weight_tons.to_d, fleet_cents: fleet_cents.to_i,
              international_cents: international_cents.to_i)
    end
  end
end
