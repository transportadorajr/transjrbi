module Dashboard
  class PlateTruckGroups
    def initialize(tenant:, plates:)
      @tenant = tenant
      @plates = plates.compact_blank.uniq
    end

    def for(plate)
      return if plate.blank?

      by_plate = TruckGroup.for_plate(truck_groups, plate:, date: Date.current)
      by_plate || (TruckGroup.for_document(truck_groups, plate:, axles: axles_by_plate[plate], date: Date.current) if axles_by_plate[plate])
    end

    private

    attr_reader :tenant, :plates

    def truck_groups
      @truck_groups ||= tenant.truck_groups.activated.preload(:plate_periods).order(:id).to_a
    end

    def axles_by_plate
      @axles_by_plate ||= tenant.atua_transport_documents.active.not_canceled.where(plate: plates).where.not(axles: nil)
        .select('DISTINCT ON (plate) plate, axles').order(:plate, issued_at: :desc).to_h { |document| [document.plate, document.axles] }
    end
  end
end
