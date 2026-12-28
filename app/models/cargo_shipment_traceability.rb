class CargoShipmentTraceability
  def initialize(cargo_shipments)
    @cargo_shipments = cargo_shipments
  end

  def reschedules_count(cargo_shipment)
    versions_of(cargo_shipment).count { |version| version.rescheduled_attributes.any? }
  end

  def cancellation(cargo_shipment)
    versions_of(cargo_shipment).reverse.find(&:cancellation?) if cargo_shipment.canceled?
  end

  private

  attr_reader :cargo_shipments

  def versions_of(cargo_shipment)
    versions.fetch(cargo_shipment.id, [])
  end

  def versions
    @versions ||= CargoShipmentVersion.traceable.where(item_type: CargoShipment.name, item_id: cargo_shipments.map(&:id))
      .order(:created_at, :id).group_by(&:item_id)
  end
end
