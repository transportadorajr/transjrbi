module Dashboard
  class FreightSplitComparison
    CustomerRow = Data.define(:customer, :international_cents, :previous_international_cents, :weight_tons, :previous_weight_tons)

    attr_reader :month

    def initialize(month:, current:, previous:)
      @month = month
      @current = current
      @previous = previous
    end

    def previous_month
      month.prev_month
    end

    def customer_rows
      @customer_rows ||= begin
        current_totals = totals_by_customer(current)
        previous_totals = totals_by_customer(previous)

        (current_totals.keys | previous_totals.keys).map { |customer| build_row(customer, current_totals[customer], previous_totals[customer]) }
          .sort_by { |row| [-row.international_cents, -row.previous_international_cents, I18n.transliterate(row.customer.to_s).downcase] }
      end
    end

    delegate :any?, to: :customer_rows

    def international_data
      series(:international_cents, :previous_international_cents) { |cents| Money.from_cents(cents).to_f }
    end

    def weight_data
      series(:weight_tons, :previous_weight_tons, &:to_f)
    end

    private

    attr_reader :current, :previous

    def series(current_attribute, previous_attribute, &)
      [
        { name: I18n.l(month, format: :month_year), data: customer_rows.to_h { |row| [row.customer, yield(row.public_send(current_attribute))] } },
        { name: I18n.l(previous_month, format: :month_year),
          data: customer_rows.to_h { |row| [row.customer, yield(row.public_send(previous_attribute))] } },
      ]
    end

    def totals_by_customer(documents)
      customer = Arel.sql('export_rows.customer')

      Atua::TransportDocument.unscoped.from(export_rows(documents).arel.as('export_rows')).group(customer)
        .pluck(customer, sum_or_zero(Arel.sql('export_rows.international_cents')), sum_or_zero(Arel.sql('export_rows.weight_tons')))
        .to_h { |name, international_cents, weight_tons| [name.presence || I18n.t('dashboards.freight_split.no_customer'), [international_cents, weight_tons]] }
    end

    def export_rows(documents)
      documents.select(Atua::TransportDocument.customer_group_name.as('customer'),
                       Atua::TransportDocument.export_international_amount.as('international_cents'),
                       Atua::TransportDocument.export_weight_tons.as('weight_tons'))
    end

    def build_row(customer, (international_cents, weight_tons), (previous_international_cents, previous_weight_tons))
      CustomerRow.new(customer:, international_cents: international_cents.to_i, previous_international_cents: previous_international_cents.to_i,
                      weight_tons: weight_tons.to_d, previous_weight_tons: previous_weight_tons.to_d)
    end

    def sum_or_zero(expression)
      Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Sum.new([expression]), Arel::Nodes.build_quoted(0)])
    end
  end
end
