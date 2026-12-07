module FreightSplits
  class CalculateCommand
    COMPARED_ATTRIBUTES = %i[freight_split_rule_id weight_tons rate_cents fleet_amount_cents international_amount_cents international_plate
                             international_driver_code international_driver_name].freeze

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
      expected = expected_splits
      existing = splits.index_by(&:transport_document_id)
      changed = expected.reject { |document_id, attributes| unchanged?(existing[document_id], attributes) }
      stale_document_ids = existing.keys - expected.keys

      ActiveRecord::Base.transaction do
        splits.where(transport_document_id: stale_document_ids).delete_all if stale_document_ids.any?
        save(changed) if changed.any?
      end

      Result.new(saved: changed.size, removed: stale_document_ids.size)
    end

    private

    attr_reader :tenant

    def splits
      FreightSplit.where(tenant:)
    end

    def expected_splits
      rules = tenant.freight_split_rules.activated.to_a
      return {} if rules.empty?

      documents(rules).each_with_object({}) do |(document_id, issued_at, freight_cents, city, state, recipient_name, weight_tons, weight_kg, group_id), splits|
        weight = TonnageRate.weight_in_tons(weight_tons, weight_kg)
        candidates = rules.select { |rule| rule.serves?(group_id, city, state, recipient_name) }
        next if weight.nil? || candidates.empty? || issued_at.nil?

        rule = TonnageRate.for_month(candidates, issued_at.to_date.beginning_of_month)
        attributes = split_attributes(rule, weight, freight_cents.to_i)
        splits[document_id] = attributes if attributes[:international_amount_cents].positive?
      end
    end

    def documents(rules)
      tenant.atua_transport_documents.active.not_canceled.freights
        .where(document_kind: Atua::MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'])
        .where(Atua::TransportDocument.arel_table[:issue_kind].is_distinct_from(Atua::TransportDocument::VALUE_COMPLEMENT))
        .joins(:payer).where(atua_customers: { customer_group_id: rules.map(&:customer_group_id).uniq })
        .pluck(:id, :issued_at, :freight_cents, :origin_city, :origin_state, :recipient_name, :weight_tons, :weight_kg,
               Atua::Customer.arel_table[:customer_group_id])
    end

    def split_attributes(rule, weight, freight_cents)
      fleet_amount_cents = [rule.fleet_amount_cents(weight), freight_cents].min

      {
        freight_split_rule_id: rule.id, weight_tons: weight, rate_cents: rule.rate_cents, fleet_amount_cents:,
        international_amount_cents: freight_cents - fleet_amount_cents, international_plate: rule.international_plate,
        international_driver_code: rule.international_driver_code, international_driver_name: rule.international_driver_name
      }
    end

    def unchanged?(split, attributes)
      split.present? && COMPARED_ATTRIBUTES.all? { |attribute| split.public_send(attribute) == attributes[attribute] }
    end

    def save(changed)
      calculated_at = Time.current
      rows = changed.map { |document_id, attributes| attributes.merge(tenant_id: tenant.id, transport_document_id: document_id, calculated_at:) }

      FreightSplit.upsert_all(rows, unique_by: :transport_document_id)
    end
  end
end
