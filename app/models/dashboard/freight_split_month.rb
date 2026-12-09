module Dashboard
  class FreightSplitMonth
    CustomerRow = Data.define(:customer, :split_count, :unsplit_count, :split_freight_cents, :unsplit_freight_cents, :international_cents) do
      def documents_count
        split_count + unsplit_count
      end

      def split_freight
        Money.from_cents(split_freight_cents)
      end

      def unsplit_freight
        Money.from_cents(unsplit_freight_cents)
      end

      def international
        Money.from_cents(international_cents)
      end

      def total_freight_cents
        split_freight_cents + unsplit_freight_cents
      end

      def total_freight
        Money.from_cents(total_freight_cents)
      end

      def split_status
        return :not_applied if split_count.zero?
        return :applied if unsplit_count.zero?

        :partial
      end
    end

    def initialize(documents, rules:)
      @documents = documents
      @rules = rules
    end

    def customer_rows(sort: nil, direction: nil)
      rows = joined_documents.group(table[:taker_name]).pluck(table[:taker_name], *totals_sql).map do |customer, *totals|
        build_row(customer, totals)
      end

      sort_rows(rows, sort.to_s, direction.to_s)
    end

    def totals
      @totals ||= build_row(nil, joined_documents.pick(*totals_sql))
    end

    def unsplit_documents
      joined_documents.where(splits[:id].eq(nil)).where(Atua::TransportDocument.arcelor_export_condition.not).preload(:payer)
    end

    def unsplit_reason(document)
      return :no_weight if TonnageRate.weight_in_tons(document.weight_tons, document.weight_kg).nil?

      group_rules = rules.select { |rule| rule.customer_group_id == document.payer&.customer_group_id }
      origin_rules = group_rules.select { |rule| rule.origin_key == TonnageRate.origin_key(document.origin_city, document.origin_state) }
      return :origin if origin_rules.empty?
      return :recipient if origin_rules.none? { |rule| rule.serves_recipient?(document.recipient_name) }

      :no_export_share
    end

    private

    attr_reader :documents, :rules

    def joined_documents
      documents.left_joins(:freight_split)
    end

    def totals_sql
      split = splits[:id].not_eq(nil).or(Atua::TransportDocument.arcelor_export_condition)
      unsplit = Arel::Nodes::Grouping.new(split).not

      [
        sum_when(split, 1),
        sum_when(unsplit, 1),
        sum_when(split, table[:freight_cents]),
        sum_when(unsplit, table[:freight_cents]),
        sum_when(split, Atua::TransportDocument.export_international_amount),
      ]
    end

    def sum_when(condition, value)
      sum_or_zero(Arel::Nodes::Case.new.when(condition).then(value).else(0))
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

    def build_row(customer, (split_count, unsplit_count, split_freight_cents, unsplit_freight_cents, international_cents))
      CustomerRow.new(customer:, split_count: split_count.to_i, unsplit_count: unsplit_count.to_i, split_freight_cents: split_freight_cents.to_i,
                      unsplit_freight_cents: unsplit_freight_cents.to_i, international_cents: international_cents.to_i)
    end

    def sort_rows(rows, sort, direction)
      by_name = rows.sort_by { |row| I18n.transliterate(row.customer.to_s).downcase }
      return (direction == 'desc' ? by_name.reverse : by_name) if sort == 'customer'

      sign = sort == 'total' && direction == 'asc' ? 1 : -1
      by_name.sort_by.with_index { |row, index| [sign * row.total_freight_cents, index] }
    end
  end
end
