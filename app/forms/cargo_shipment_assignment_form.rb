class CargoShipmentAssignmentForm < BaseForm
  include CargoShipmentChangeReason

  attribute :employee_id, :integer
  attribute :plate, :string
  attribute :forwarding_note, :string

  before_validation :normalize_fields

  validates :plate, presence: true, if: :employee_id
  validates :plate, format: { with: CargoShipment::PLATE_FORMAT }, allow_nil: true
  validate :driver_or_third_party_must_be_present
  validate :employee_must_be_a_driver

  attr_accessor :cargo_shipment

  delegate :id, :persisted?, :tenant, to: :cargo_shipment

  class << self
    def for_cargo_shipment(cargo_shipment)
      new(cargo_shipment:, **cargo_shipment.slice(:employee_id, :plate, :forwarding_note).symbolize_keys)
    end
  end

  def drivers
    tenant.employees.active_drivers.or(tenant.employees.where(id: cargo_shipment.employee_id)).order(:name)
  end

  def vehicles
    tenant.atua_vehicles.own_tractors.active.order(:plate)
  end

  def stored_values
    self.class.for_cargo_shipment(cargo_shipment).attributes.compact_blank
  end

  def submit
    cargo_shipment.update_with_reason!(shipment_attributes, **change_reason)
  end

  private

  def shipment_attributes
    { employee_id:, plate:, forwarding_note: }
  end

  def normalize_fields
    self.forwarding_note = forwarding_note.to_s.squish.presence
    self.plate = Atua::Vehicle.normalize_plate(plate).presence
  end

  def driver_or_third_party_must_be_present
    return if employee_id.present? || forwarding_note.present?
    return if cargo_shipment.forwarded? && plate.blank?

    errors.add(:base, :blank_forwarding)
  end

  def employee_must_be_a_driver
    return if employee_id.blank? || drivers.exists?(employee_id)

    errors.add(:employee_id, :invalid)
  end
end
