module Dashboard
  class FreightSplitSummary
    MONTH_FORMAT = '%Y-%m'.freeze

    Row = Data.define(:documents_count, :weight_tons, :fleet_cents, :international_cents) do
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

    class << self
      def month(param)
        Date.strptime(param.to_s, MONTH_FORMAT)
      rescue Date::Error
        Date.current.beginning_of_month
      end
    end

    def initialize(documents)
      @documents = documents
    end

    def totals
      @totals ||= build_row(documents.pick(*totals_sql))
    end

    def document_rows
      documents.select(table[Arel.star], Atua::TransportDocument.export_fleet_amount.as('export_fleet_cents'),
                       Atua::TransportDocument.export_international_amount.as('export_international_cents'),
                       Atua::TransportDocument.export_weight_tons.as('export_weight_tons'))
        .preload(:driver)
    end

    private

    attr_reader :documents

    def totals_sql
      [
        table[:id].count,
        sum_or_zero(Atua::TransportDocument.export_weight_tons),
        sum_or_zero(Atua::TransportDocument.export_fleet_amount),
        sum_or_zero(Atua::TransportDocument.export_international_amount),
      ]
    end

    def sum_or_zero(expression)
      Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Sum.new([expression]), Arel::Nodes.build_quoted(0)])
    end

    def table
      Atua::TransportDocument.arel_table
    end

    def build_row((documents_count, weight_tons, fleet_cents, international_cents))
      Row.new(documents_count: documents_count.to_i, weight_tons: weight_tons.to_d, fleet_cents: fleet_cents.to_i,
              international_cents: international_cents.to_i)
    end
  end
end
