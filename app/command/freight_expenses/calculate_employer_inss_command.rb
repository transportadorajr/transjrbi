module FreightExpenses
  class CalculateEmployerInssCommand
    CUSTOMER_GROUP_NAMES = CalculateThirdPartyFreightCommand::CUSTOMER_GROUP_NAMES
    EMPLOYER_INSS_FIELD = 'vl_inss_patronal'.freeze
    COMPARED_ATTRIBUTES = %i[base_cents amount_cents].freeze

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
      existing = employer_inss.index_by(&:transport_document_id)
      changed = expected.reject { |document_id, attributes| unchanged?(existing[document_id], attributes) }
      stale_document_ids = existing.keys - expected.keys

      ActiveRecord::Base.transaction do
        employer_inss.where(transport_document_id: stale_document_ids).delete_all if stale_document_ids.any?
        save(changed) if changed.any?
      end

      Result.new(saved: changed.size, removed: stale_document_ids.size)
    end

    private

    attr_reader :tenant

    def employer_inss
      tenant.freight_expenses.employer_inss
    end

    def expected_expenses
      ownership = VehicleOwnership.for(tenant)

      documents.each_with_object({}) do |(document_id, plate, vehicle_ownership, value), expenses|
        amount_cents = (value.to_d * 100).round
        next unless amount_cents.positive? && ownership.third_party?(plate, vehicle_ownership)

        expenses[document_id] = { base_cents: amount_cents, amount_cents: }
      end
    end

    def documents
      tenant.atua_transport_documents.active.not_canceled
        .joins(:taker).where(atua_customers: { customer_group_id: tenant.customer_groups.where(name: CUSTOMER_GROUP_NAMES).select(:id) })
        .pluck(:id, :plate, :vehicle_ownership, employer_inss_value)
    end

    def employer_inss_value
      Arel::Nodes::InfixOperation.new('->>', Atua::TransportDocument.arel_table[:raw_data], Arel::Nodes.build_quoted(EMPLOYER_INSS_FIELD))
    end

    def unchanged?(expense, attributes)
      expense.present? && COMPARED_ATTRIBUTES.all? { |attribute| expense.public_send(attribute) == attributes[attribute] }
    end

    def save(changed)
      calculated_at = Time.current
      rows = changed.map do |document_id, attributes|
        attributes.merge(tenant_id: tenant.id, transport_document_id: document_id, kind_type: 'employer_inss', calculated_at:)
      end

      FreightExpense.upsert_all(rows, unique_by: %i[transport_document_id kind_type])
    end
  end
end
