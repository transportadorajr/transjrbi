module FreightExpenses
  class CalculateInsuranceCommand
    COMPARED_ATTRIBUTES = %i[
      insurance_rate_id base_cents percentage national_iof_percentage national_iof_cents international_percentage
      international_insurance_cents iof_percentage iof_cents amount_cents
    ].freeze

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
      existing = insurances.index_by(&:transport_document_id)
      changed = expected.reject { |document_id, attributes| unchanged?(existing[document_id], attributes) }
      stale_document_ids = existing.keys - expected.keys

      ActiveRecord::Base.transaction do
        insurances.where(transport_document_id: stale_document_ids).delete_all if stale_document_ids.any?
        save(changed) if changed.any?
      end

      Result.new(saved: changed.size, removed: stale_document_ids.size)
    end

    private

    attr_reader :tenant

    def insurances
      tenant.freight_expenses.insurance
    end

    def expected_expenses
      rates = InsuranceRate.where(tenant:).to_a
      return {} if rates.empty?

      documents.each_with_object({}) do |(document_id, issued_at, goods_value_cents, state, cargo_destination), expenses|
        rate = InsuranceRate.for_date(rates, issued_on(issued_at))
        export = cargo_destination == 'export' || CommissionRule.foreign_destination?(state)
        expenses[document_id] = expense_attributes(rate, goods_value_cents.to_i, export)
      end
    end

    def documents
      tenant.atua_transport_documents.commissionable.with_valid_manifest
        .pluck(:id, :issued_at, :goods_value_cents, :destination_state, :cargo_destination_type)
    end

    def issued_on(issued_at)
      issued_at ? issued_at.in_time_zone.to_date : Date.current
    end

    def expense_attributes(rate, base_cents, export)
      insurance_cents = rate.insurance_cents(base_cents)
      national_iof_cents = rate.national_iof_cents(insurance_cents)
      international_insurance_cents = export ? rate.international_insurance_cents(base_cents) : 0
      iof_cents = rate.iof_cents(international_insurance_cents)

      {
        insurance_rate_id: rate.id,
        base_cents:,
        percentage: rate.insurance_percentage,
        national_iof_percentage: rate.national_iof_percentage,
        national_iof_cents:,
        international_percentage: export ? rate.international_insurance_percentage : nil,
        international_insurance_cents:,
        iof_percentage: export ? rate.iof_percentage : 0,
        iof_cents:,
        amount_cents: insurance_cents + national_iof_cents + international_insurance_cents + iof_cents,
      }
    end

    def unchanged?(expense, attributes)
      expense.present? && COMPARED_ATTRIBUTES.all? { |attribute| expense.public_send(attribute) == attributes[attribute] }
    end

    def save(changed)
      calculated_at = Time.current
      rows = changed.map do |document_id, attributes|
        attributes.merge(tenant_id: tenant.id, transport_document_id: document_id, kind_type: 'insurance', calculated_at:)
      end

      FreightExpense.upsert_all(rows, unique_by: %i[transport_document_id kind_type])
    end
  end
end
