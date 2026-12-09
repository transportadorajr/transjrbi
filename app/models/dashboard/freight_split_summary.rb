module Dashboard
  class FreightSplitSummary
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

    def initialize(documents)
      @documents = documents
    end

    def month_rows
      @month_rows ||= documents.group(month_sql).order(month_sql.desc).pluck(month_sql, *totals_sql)
        .map { |month, *totals| build_row(month.to_date, totals) }
    end

    def totals
      @totals ||= build_row(nil, documents.pick(*totals_sql))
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

    def month_sql
      Arel::Nodes::NamedFunction.new('DATE_TRUNC', [Arel::Nodes.build_quoted('month'), Arel.sql(Atua::TransportDocument.issued_on_sql)])
    end

    def build_row(month, (documents_count, weight_tons, fleet_cents, international_cents))
      Row.new(month:, documents_count: documents_count.to_i, weight_tons: weight_tons.to_d, fleet_cents: fleet_cents.to_i,
              international_cents: international_cents.to_i)
    end
  end
end
