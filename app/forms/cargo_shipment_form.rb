class CargoShipmentForm < BaseForm
  attribute :customer_name, :string
  attribute :origin_city_id, :integer
  attribute :destination_city, :string
  attribute :destination_state, :string
  attribute :loading_on, :date
  attribute :weight_tons, :string
  attribute :truck_group_id, :integer
  attribute :employee_id, :integer
  attribute :forwarding_note, :string
  attribute :notes, :string
  attribute :prioritized, :boolean, default: false

  before_validation :normalize_fields

  validates :customer_name, :origin_city_id, :destination_state, :loading_on, presence: true
  validates :destination_state, format: { with: /\A[A-Z]{2}\z/ }, allow_blank: true
  validate :weight_tons_must_be_positive
  validate :origin_city_must_belong_to_tenant
  validate :truck_group_must_belong_to_tenant
  validate :employee_must_be_a_driver

  attr_accessor :tenant
  attr_writer :cargo_shipment

  delegate :id, :persisted?, to: :cargo_shipment

  class << self
    def for_cargo_shipment(shipment)
      form = new(
        customer_name: shipment.customer_name, origin_city_id: shipment.origin_city_id, destination_city: shipment.destination_city,
        destination_state: shipment.destination_state, loading_on: shipment.loading_on, weight_tons: format_decimal(shipment.weight_tons),
        truck_group_id: shipment.truck_group_id, employee_id: shipment.employee_id, forwarding_note: shipment.forwarding_note,
        notes: shipment.notes, prioritized: shipment.prioritized?, tenant: shipment.tenant
      )
      form.cargo_shipment = shipment
      form
    end
  end

  def cargo_shipment
    @cargo_shipment ||= tenant.cargo_shipments.new
  end

  def origin_cities
    tenant.cities.activated.or(tenant.cities.where(id: cargo_shipment.origin_city_id)).order(:name, :state)
  end

  def truck_groups
    tenant.truck_groups.activated.or(tenant.truck_groups.where(id: cargo_shipment.truck_group_id)).order(:name)
  end

  def drivers
    active = tenant.employees.activated.where(dismissed_on: nil).by_area_type(JobPosition.area_types[:driver])

    active.or(tenant.employees.where(id: cargo_shipment.employee_id)).order(:name)
  end

  def weight_tons_value
    self.class.parse_decimal(weight_tons)
  end

  def submit
    cargo_shipment.update!(
      customer_name:, origin_city_id:, destination_city:, destination_state:, loading_on:, weight_tons: weight_tons_value, truck_group_id:,
      employee_id:, forwarding_note:, notes:, prioritized:
    )
  end

  private

  def normalize_fields
    self.customer_name = customer_name.to_s.squish.upcase
    self.destination_city = destination_city.to_s.squish.presence
    self.destination_state = destination_state.to_s.squish.upcase
    self.forwarding_note = forwarding_note.to_s.squish.presence
    self.notes = notes.to_s.strip.presence
  end

  def weight_tons_must_be_positive
    return if weight_tons.blank? || weight_tons_value&.positive?

    errors.add(:weight_tons, :greater_than, count: 0)
  end

  def origin_city_must_belong_to_tenant
    return if origin_city_id.blank? || origin_cities.exists?(origin_city_id)

    errors.add(:origin_city_id, :invalid)
  end

  def truck_group_must_belong_to_tenant
    return if truck_group_id.blank? || truck_groups.exists?(truck_group_id)

    errors.add(:truck_group_id, :invalid)
  end

  def employee_must_be_a_driver
    return if employee_id.blank? || drivers.exists?(employee_id)

    errors.add(:employee_id, :invalid)
  end
end
