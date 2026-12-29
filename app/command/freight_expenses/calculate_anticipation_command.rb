module FreightExpenses
  class CalculateAnticipationCommand
    COMPARED_ATTRIBUTES = %i[anticipation_rate_id base_cents anticipation_percentage amount_cents].freeze

    Result = Data.define(:saved, :removed)

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      expected = expected_expenses
      existing = anticipations.index_by(&:transport_document_id)
      changed = expected.reject { |document_id, attributes| unchanged?(existing[document_id], attributes) }
      stale_document_ids = existing.keys - expected.keys

      ActiveRecord::Base.transaction do
        anticipations.where(transport_document_id: stale_document_ids).delete_all if stale_document_ids.any?
        save(changed) if changed.any?
      end

      Result.new(saved: changed.size, removed: stale_document_ids.size)
    end

    private

    attr_reader :tenant

    def anticipations
      tenant.freight_expenses.anticipation
    end

    def expected_expenses
      rates = AnticipationRate.where(tenant:).to_a.group_by(&:customer_group_id)
      return {} if rates.empty?

      documents(rates.keys).each_with_object({}) do |(document_id, issued_at, freight_cents, group_id), expenses|
        rate = AnticipationRate.for_date(rates.fetch(group_id), issued_on(issued_at))
        expenses[document_id] = expense_attributes(rate, freight_cents.to_i) if rate&.percentage&.positive?
      end
    end

    def documents(customer_group_ids)
      tenant.atua_transport_documents.commissionable.joins(:taker).where(atua_customers: { customer_group_id: customer_group_ids })
        .pluck(:id, :issued_at, :freight_cents, Atua::Customer.arel_table[:customer_group_id])
    end

    def issued_on(issued_at)
      issued_at ? issued_at.in_time_zone.to_date : Date.current
    end

    def expense_attributes(rate, base_cents)
      {
        anticipation_rate_id: rate.id,
        base_cents:,
        anticipation_percentage: rate.percentage,
        amount_cents: rate.amount_cents(base_cents),
      }
    end

    def unchanged?(expense, attributes)
      expense.present? && COMPARED_ATTRIBUTES.all? { |attribute| expense.public_send(attribute) == attributes[attribute] }
    end

    def save(changed)
      calculated_at = Time.current
      rows = changed.map do |document_id, attributes|
        attributes.merge(tenant_id: tenant.id, transport_document_id: document_id, kind_type: 'anticipation', calculated_at:)
      end

      FreightExpense.upsert_all(rows, unique_by: %i[transport_document_id kind_type])
    end
  end
end
