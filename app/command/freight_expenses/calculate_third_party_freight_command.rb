module FreightExpenses
  class CalculateThirdPartyFreightCommand
    CUSTOMER_GROUP_NAMES = %w[GERDAU].freeze
    COMPARED_ATTRIBUTES = %i[base_cents amount_cents].freeze

    Result = Data.define(:saved, :removed)
    Document = Data.define(:id, :plate, :manifest_numbers, :freight_cents, :driver_freight_cents, :vehicle_ownership)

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
      existing = provisions.index_by(&:transport_document_id)
      changed = expected.reject { |document_id, attributes| unchanged?(existing[document_id], attributes) }
      stale_document_ids = existing.keys - expected.keys

      ActiveRecord::Base.transaction do
        provisions.where(transport_document_id: stale_document_ids).delete_all if stale_document_ids.any?
        save(changed) if changed.any?
      end

      Result.new(saved: changed.size, removed: stale_document_ids.size)
    end

    private

    attr_reader :tenant

    def provisions
      tenant.freight_expenses.third_party_freight
    end

    def expected_expenses
      trips.each_with_object({}) do |trip, expenses|
        driver_freight_cents = trip.sum { |document| document.driver_freight_cents.to_i }
        expenses.merge!(allocate(trip, driver_freight_cents)) if driver_freight_cents.positive?
      end
    end

    def trips
      documents.group_by(&:plate).values.flat_map { |plate_documents| trips_of(plate_documents) }
    end

    def trips_of(plate_documents)
      without_manifest, with_manifest = plate_documents.partition { |document| document.manifest_numbers.empty? }
      grouped = with_manifest.each_with_object([]) do |document, groups|
        linked = groups.select { |group| group.any? { |other| other.manifest_numbers.intersect?(document.manifest_numbers) } }
        groups.reject! { |group| linked.include?(group) }
        groups << [*linked.flatten, document]
      end

      grouped + without_manifest.zip
    end

    def documents
      ownership = VehicleOwnership.for(tenant)

      third_party_documents.map { |row| Document.new(*row) }.select { |document| ownership.third_party?(document.plate, document.vehicle_ownership) }
    end

    def third_party_documents
      tenant.atua_transport_documents.active.not_canceled.where(complemented_transport_document_id: nil)
        .joins(:taker).where(atua_customers: { customer_group_id: tenant.customer_groups.where(name: CUSTOMER_GROUP_NAMES).select(:id) })
        .pluck(:id, :plate, :manifest_numbers, :freight_cents, :driver_freight_cents, :vehicle_ownership)
    end

    def allocate(trip, driver_freight_cents)
      freight_cents = trip.sum { |document| document.freight_cents.to_i }
      remaining_cents = driver_freight_cents
      ordered = trip.sort_by(&:id)

      ordered.each_with_index.to_h do |document, index|
        amount_cents = index == ordered.size - 1 ? remaining_cents : share_of(document, driver_freight_cents, freight_cents, ordered.size)
        remaining_cents -= amount_cents

        [document.id, { base_cents: driver_freight_cents, amount_cents: }]
      end
    end

    def share_of(document, driver_freight_cents, freight_cents, size)
      return driver_freight_cents / size if freight_cents.zero?

      (driver_freight_cents * document.freight_cents.to_i.to_r / freight_cents).round
    end

    def unchanged?(expense, attributes)
      expense.present? && COMPARED_ATTRIBUTES.all? { |attribute| expense.public_send(attribute) == attributes[attribute] }
    end

    def save(changed)
      calculated_at = Time.current
      rows = changed.map do |document_id, attributes|
        attributes.merge(tenant_id: tenant.id, transport_document_id: document_id, kind_type: 'third_party_freight', calculated_at:)
      end

      FreightExpense.upsert_all(rows, unique_by: %i[transport_document_id kind_type])
    end
  end
end
