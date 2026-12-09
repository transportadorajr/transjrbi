module Dashboard
  class ExportBilling
    module Amounts
      def billing
        Money.from_cents(billing_cents)
      end

      def split
        Money.from_cents(split_cents)
      end

      def total
        Money.from_cents(total_cents)
      end

      def total_cents
        billing_cents + split_cents
      end
    end

    Row = Data.define(:month, :documents_count, :billing_cents, :split_cents) do
      extend ActiveModel::Naming
      include Amounts

      def confirmation_name
        I18n.l(month, format: :month_year)
      end
    end

    CustomerRow = Data.define(:customer, :billing_count, :split_count, :billing_cents, :split_cents) do
      include Amounts

      def documents_count
        billing_count + split_count
      end

      def split_status
        return :not_applied if split_count.zero?
        return :applied if billing_count.zero?

        :partial
      end
    end

    def initialize(documents)
      @documents = documents
    end

    def month_rows
      @month_rows ||= documents.group(month_sql).order(month_sql.desc).pluck(month_sql, *totals_sql)
        .map { |month, *totals| build_row(month.to_date, totals) }
    end

    def customer_rows(sort: nil, direction: nil)
      rows = documents.group(table[:taker_name]).pluck(table[:taker_name], *customer_totals_sql).map do |customer, *totals|
        build_customer_row(customer, totals)
      end

      sort_customer_rows(rows, sort.to_s, direction.to_s)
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
      [table[:id].count, sum_or_zero(billing_sql), sum_or_zero(splits[:international_amount_cents])]
    end

    def customer_totals_sql
      [
        count_when(splits[:id].eq(nil)),
        count_when(splits[:id].not_eq(nil)),
        sum_or_zero(billing_sql),
        sum_or_zero(splits[:international_amount_cents]),
      ]
    end

    def billing_sql
      Arel::Nodes::Case.new.when(splits[:id].eq(nil)).then(table[:freight_cents]).else(0)
    end

    def count_when(condition)
      sum_or_zero(Arel::Nodes::Case.new.when(condition).then(1).else(0))
    end

    def sum_or_zero(expression)
      Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Sum.new([expression]), Arel::Nodes.build_quoted(0)])
    end

    def table
      Atua::TransportDocument.arel_table
    end

    def splits
      FreightSplit.arel_table
    end

    def month_sql
      Arel::Nodes::NamedFunction.new('DATE_TRUNC', [Arel::Nodes.build_quoted('month'), Arel.sql(Atua::TransportDocument.issued_on_sql)])
    end

    def build_row(month, (documents_count, billing_cents, split_cents))
      Row.new(month:, documents_count: documents_count.to_i, billing_cents: billing_cents.to_i, split_cents: split_cents.to_i)
    end

    def build_customer_row(customer, (billing_count, split_count, billing_cents, split_cents))
      CustomerRow.new(customer:, billing_count: billing_count.to_i, split_count: split_count.to_i, billing_cents: billing_cents.to_i,
                      split_cents: split_cents.to_i)
    end

    def sort_customer_rows(rows, sort, direction)
      by_name = rows.sort_by { |row| customer_sort_key(row) }
      return (direction == 'desc' ? by_name.reverse : by_name) if sort == 'customer'

      sign = sort == 'total' && direction == 'asc' ? 1 : -1
      by_name.sort_by.with_index { |row, index| [sign * row.total_cents, index] }
    end

    def customer_sort_key(row)
      I18n.transliterate(row.customer.to_s).downcase
    end
  end
end
