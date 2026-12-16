class CargoShipmentForm < BaseForm
  attribute :customer_code, :integer
  attribute :origin_city_id, :integer
  attribute :destination_city, :string
  attribute :destination_state, :string
  attribute :loading_on, :date
  attribute :delivery_on, :date
  attribute :weight_tons, :string
  attribute :truck_group_id, :integer
  attribute :vehicle_types, default: -> { [] }
  attribute :employee_id, :integer
  attribute :forwarding_note, :string
  attribute :notes, :string
  attribute :prioritized, :boolean, default: false

  before_validation :normalize_fields

  validates :customer_code, :origin_city_id, :destination_state, :loading_on, presence: true
  validates :destination_state, format: { with: /\A[A-Z]{2}\z/ }, allow_blank: true
  validate :weight_tons_must_be_positive
  validate :delivery_on_must_not_precede_loading_on
  validate :customer_must_have_a_cnpj
  validate :vehicle_types_must_be_known
  validate :origin_city_must_belong_to_tenant
  validate :truck_group_must_belong_to_tenant
  validate :employee_must_be_a_driver

  attr_accessor :tenant
  attr_writer :cargo_shipment

  delegate :id, :persisted?, to: :cargo_shipment

  class << self
    def for_cargo_shipment(shipment)
      form = new(
        customer_code: shipment.customer_code, origin_city_id: shipment.origin_city_id, destination_city: shipment.destination_city,
        destination_state: shipment.destination_state, loading_on: shipment.loading_on, delivery_on: shipment.delivery_on,
        weight_tons: format_decimal(shipment.weight_tons), truck_group_id: shipment.truck_group_id, vehicle_types: shipment.vehicle_types,
        employee_id: shipment.employee_id, forwarding_note: shipment.forwarding_note, notes: shipment.notes, prioritized: shipment.prioritized?,
        tenant: shipment.tenant
      )
      form.cargo_shipment = shipment
      form
    end
  end

  def cargo_shipment
    @cargo_shipment ||= tenant.cargo_shipments.new
  end

  def customers
    tenant.atua_customers.with_cnpj.or(tenant.atua_customers.where(code: cargo_shipment.customer_code))
      .order(:name, :code)
  end

  def customer
    @customer ||= customers.find_by(code: customer_code) if customer_code
  end

  def origin_cities
    tenant.cities.activated.or(tenant.cities.where(id: cargo_shipment.origin_city_id)).order(:name, :state)
  end

  def truck_groups
    tenant.truck_groups.activated.or(tenant.truck_groups.where(id: cargo_shipment.truck_group_id)).order(:name)
  end

  def drivers
    tenant.employees.active_drivers.or(tenant.employees.where(id: cargo_shipment.employee_id)).order(:name)
  end

  def weight_tons_value
    self.class.parse_decimal(weight_tons)
  end

  def submit
    cargo_shipment.update!(
      customer_code:, customer_name: customer_name_value, origin_city_id:, destination_city:, destination_state:, loading_on:, delivery_on:,
      weight_tons: weight_tons_value, truck_group_id:, vehicle_types:, employee_id:, forwarding_note:, notes:, prioritized:
    )
  end

  private

  def normalize_fields
    self.vehicle_types = Array(vehicle_types).compact_blank.map(&:to_s).uniq
    self.destination_city = destination_city.to_s.squish.presence
    self.destination_state = destination_state.to_s.squish.upcase
    self.forwarding_note = forwarding_note.to_s.squish.presence
    self.notes = notes.to_s.strip.presence
  end

  def customer_name_value
    (customer.name.presence || customer.trade_name.presence || customer.code.to_s).squish.upcase
  end

  def delivery_on_must_not_precede_loading_on
    return if delivery_on.blank? || loading_on.blank? || delivery_on >= loading_on

    errors.add(:delivery_on, :before_loading_on)
  end

  def customer_must_have_a_cnpj
    return if customer_code.blank? || customer

    errors.add(:customer_code, :invalid)
  end

  def vehicle_types_must_be_known
    return if (vehicle_types - CargoShipment::VEHICLE_TYPES).empty?

    errors.add(:vehicle_types, :inclusion)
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
