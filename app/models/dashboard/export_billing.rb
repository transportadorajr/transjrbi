module Dashboard
  class ExportBilling
    Row = Data.define(:month, :documents_count, :billing_cents, :split_cents) do
      def billing
        Money.from_cents(billing_cents)
      end

      def split
        Money.from_cents(split_cents)
      end

      def total
        Money.from_cents(billing_cents + split_cents)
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

    def listed_documents
      documents.preload(:freight_split)
    end

    private

    attr_reader :documents

    def totals_sql
      splits = FreightSplit.arel_table
      billing = Arel::Nodes::Case.new.when(splits[:id].eq(nil)).then(table[:freight_cents]).else(0)

      [
        table[:id].count,
        sum_or_zero(billing),
        sum_or_zero(splits[:international_amount_cents]),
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

    def build_row(month, (documents_count, billing_cents, split_cents))
      Row.new(month:, documents_count: documents_count.to_i, billing_cents: billing_cents.to_i, split_cents: split_cents.to_i)
    end
  end
end
