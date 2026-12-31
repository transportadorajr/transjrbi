class CargoShipmentAssignmentForm < BaseForm
  include CargoShipmentChangeReason

  attribute :employee_id, :integer
  attribute :plate, :string
  attribute :trailer_plate, :string

  before_validation :normalize_fields

  validates :plate, presence: true, if: :employee_id
  validates :plate, :trailer_plate, format: { with: CargoShipment::PLATE_FORMAT }, allow_nil: true
  validate :driver_must_be_present
  validate :employee_must_be_a_driver

  attr_accessor :cargo_shipment

  delegate :id, :persisted?, :tenant, to: :cargo_shipment

  class << self
    def for_cargo_shipment(cargo_shipment)
      new(cargo_shipment:, **cargo_shipment.slice(:employee_id, :plate, :trailer_plate).symbolize_keys)
    end
  end

  def drivers
    tenant.employees.active_shipment_drivers.or(tenant.employees.where(id: cargo_shipment.employee_id)).preload(:job_position).order(:name)
  end

  def vehicles
    tenant.atua_vehicles.own_tractors.active.order(:plate)
  end

  def trailers
    tenant.atua_vehicles.own_fleet.trailers.active.order(:plate)
  end

  def stored_values
    cargo_shipment.slice(*shipment_attributes.keys).compact_blank
  end

  def submit
    cargo_shipment.update_with_reason!(shipment_attributes, **change_reason)
  end

  private

  def shipment_attributes
    { employee_id:, plate:, trailer_plate:, forwarding_note: nil }
  end

  def normalize_fields
    self.plate = Atua::Vehicle.normalize_plate(plate).presence
    self.trailer_plate = Atua::Vehicle.normalize_plate(trailer_plate).presence
  end

  def driver_must_be_present
    return if employee_id.present?
    return if cargo_shipment.forwarded? && plate.blank? && trailer_plate.blank?

    errors.add(:base, :blank_forwarding)
  end

  def employee_must_be_a_driver
    return if employee_id.blank? || drivers.exists?(employee_id)

    errors.add(:employee_id, :invalid)
  end
end
