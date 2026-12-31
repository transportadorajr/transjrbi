class CargoShipmentForwardingForm < BaseForm
  attribute :employee_id, :integer
  attribute :cargo_shipment_id, :integer
  attribute :macro_region_id, :string
  attribute :plate, :string
  attribute :trailer_plate, :string

  before_validation :normalize_plates

  validates :employee_id, :cargo_shipment_id, presence: true
  validates :plate, presence: true, if: :employee
  validates :plate, :trailer_plate, format: { with: CargoShipment::PLATE_FORMAT }, allow_nil: true
  validate :employee_must_be_an_active_driver
  validate :cargo_shipment_must_be_compatible

  attr_accessor :tenant

  def employee
    @employee ||= tenant.employees.active_drivers.find_by(id: employee_id) if employee_id
  end

  def supply_row
    return if employee.nil?

    @supply_row ||= supply.row_for(employee)
  end

  def cargo_shipments
    supply_row ? supply.compatible_shipments(supply_row) : CargoShipment.none
  end

  def cargo_shipment
    @cargo_shipment ||= cargo_shipments.find_by(id: cargo_shipment_id) if cargo_shipment_id
  end

  def submit
    cargo_shipment.update!(employee:, plate:, trailer_plate:)
  end

  def vehicles
    tenant.atua_vehicles.own_tractors.active.order(:plate)
  end

  def trailers
    tenant.atua_vehicles.own_fleet.trailers.active.order(:plate)
  end

  private

  def normalize_plates
    self.plate = Atua::Vehicle.normalize_plate(plate).presence || supply_row&.plate
    self.trailer_plate = Atua::Vehicle.normalize_plate(trailer_plate).presence
  end

  def supply
    @supply ||= Dashboard::CargoSupply.new(tenant:, macro_region_id:)
  end

  def employee_must_be_an_active_driver
    return if employee_id.blank? || employee

    errors.add(:employee_id, :invalid)
  end

  def cargo_shipment_must_be_compatible
    return if cargo_shipment_id.blank? || employee.nil? || cargo_shipment

    errors.add(:cargo_shipment_id, :invalid)
  end
end
