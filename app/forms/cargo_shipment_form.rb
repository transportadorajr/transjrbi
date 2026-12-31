class CargoShipmentForm < BaseForm
  include CargoShipmentChangeReason

  CARGO_ATTRIBUTES = %i[customer_code order_number origin_city_id destination_city destination_state loading_on delivery_on delivery_time axles
                        body_type sender_name recipient_name unloading_contact_name unloading_contact_phone negotiator_id operator_id notes prioritized].freeze
  ORDER_NUMBER_LENGTH = 60
  PHONE_FORMAT = /\A\d{10,11}\z/

  attribute :customer_code, :integer
  attribute :order_number, :string
  attribute :origin_city_id, :integer
  attribute :suggested_origin_city_id, :integer
  attribute :destination_city, :string
  attribute :destination_state, :string
  attribute :loading_on, :date
  attribute :delivery_on, :date
  attribute :delivery_time, :string
  attribute :weight_tons, :string
  attribute :axles, default: -> { [] }
  attribute :body_type, default: -> { [] }
  attribute :sender_name, :string
  attribute :recipient_name, :string
  attribute :unloading_contact_name, :string
  attribute :unloading_contact_phone, :string
  attribute :negotiator_id, :integer
  attribute :operator_id, :integer
  attribute :freight_rate_type, :string
  attribute :freight_rate, :string
  attribute :freight_total, :string
  attribute :notes, :string
  attribute :prioritized, :boolean, default: false

  before_validation :normalize_fields

  validates :customer_code, :origin_city_id, :destination_state, :loading_on, presence: true
  validates :order_number, presence: true, if: :order_number_required?
  validates :order_number, length: { maximum: ORDER_NUMBER_LENGTH }
  validates :destination_state, format: { with: /\A[A-Z]{2}\z/ }, allow_blank: true
  validates :delivery_time, format: { with: CargoShipment::DELIVERY_TIME_FORMAT }, allow_nil: true
  validates :unloading_contact_phone, format: { with: PHONE_FORMAT }, allow_nil: true
  validates :freight_rate_type, inclusion: { in: CargoShipment.freight_rate_types.keys }, allow_nil: true
  validate :weight_tons_must_be_positive
  validate :delivery_on_must_not_precede_loading_on
  validate :customer_must_be_selectable
  validate :axles_and_body_type_must_be_known
  validate :origin_city_must_belong_to_tenant
  validate :staff_must_be_selectable
  validate :freight_value_must_be_positive

  attr_accessor :tenant, :user
  attr_writer :cargo_shipment

  delegate :id, :persisted?, to: :cargo_shipment

  class << self
    def for_cargo_shipment(shipment)
      form = new(
        **shipment.slice(*CARGO_ATTRIBUTES).symbolize_keys, weight_tons: format_decimal(shipment.weight_tons),
                                                            freight_rate_type: shipment.freight_rate_type, freight_rate: format_cents(shipment.freight_rate_cents),
                                                            freight_total: format_cents(shipment.freight_total_cents), tenant: shipment.tenant
      )
      form.cargo_shipment = shipment
      form
    end
  end

  def cargo_shipment
    @cargo_shipment ||= tenant.cargo_shipments.new(created_by: user)
  end

  def customers
    selectable_customers.or(tenant.atua_customers.where(code: cargo_shipment.customer_code)).order(:name, :code)
  end

  def customer_options
    CargoShipmentCustomerOptions.new(customers, selected_code: customer_code).rows
  end

  def customer
    @customer ||= customers.find_by(code: customer_code) if customer_code
  end

  def stored_values
    return {} unless persisted?

    stored = self.class.for_cargo_shipment(cargo_shipment)
    derived = stored.freight_rate_type == 'per_ton' ? %w[freight_total] : []

    stored.attributes.except(*derived).compact_blank
  end

  def order_number_required?
    customer&.customer_group&.requires_order_number? || false
  end

  def order_number_customer_codes
    customers.where(customer_group_id: tenant.customer_groups.requires_order_number.select(:id)).pluck(:code)
  end

  def origin_cities
    tenant.cities.activated.or(tenant.cities.where(id: cargo_shipment.origin_city_id)).order(:name, :state)
  end

  def suggest_origin_city
    return if persisted?

    chosen = origin_city_id.present? && origin_city_id != suggested_origin_city_id
    self.suggested_origin_city_id = chosen ? nil : CargoShipmentOriginCity.new(tenant, customer).suggestion&.id
    self.origin_city_id = suggested_origin_city_id unless chosen
  end

  def staff
    tenant.employees.cargo_shipment_staff.or(tenant.employees.where(id: [cargo_shipment.negotiator_id, cargo_shipment.operator_id].compact))
      .order(:name, :id)
  end

  def weight_tons_value
    self.class.parse_decimal(weight_tons)
  end

  def submit
    cargo_shipment.update_with_reason!({ **shipment_attributes, customer_name: customer_name_value }, **change_reason)
  end

  private

  def shipment_attributes
    { **attributes.symbolize_keys.slice(*CARGO_ATTRIBUTES), weight_tons: weight_tons_value, **freight_attributes }
  end

  def normalize_fields
    normalize_lists
    normalize_texts
    self.destination_state = destination_state.to_s.squish.upcase
    self.unloading_contact_phone = unloading_contact_phone.to_s.gsub(/\D/, '').presence
    self.notes = notes.to_s.strip.presence
  end

  def normalize_lists
    self.axles = Array(axles).compact_blank.map(&:to_i).uniq.sort
    self.body_type = Array(body_type).compact_blank.map(&:to_s).uniq
  end

  def normalize_texts
    %i[order_number destination_city sender_name recipient_name unloading_contact_name delivery_time freight_rate_type].each do |name|
      public_send(:"#{name}=", public_send(name).to_s.squish.presence)
    end
  end

  def selectable_customers
    customers = tenant.atua_customers.with_cnpj
    groups = tenant.customer_groups.in_cargo_shipments

    groups.exists? ? customers.where(customer_group_id: groups.select(:id)) : customers
  end

  def freight_attributes
    case freight_rate_type
    when 'per_ton' then { freight_rate_type:, freight_rate_cents: self.class.parse_cents(freight_rate) }
    when 'full' then { freight_rate_type:, freight_rate_cents: nil, freight_total_cents: self.class.parse_cents(freight_total) }
    else { freight_rate_type: nil, freight_rate_cents: nil, freight_total_cents: nil }
    end
  end

  def customer_name_value
    return cargo_shipment.customer_name if cargo_shipment.persisted? && cargo_shipment.customer_code == customer_code

    CargoShipmentCustomerOptions.name_of(customer).squish.upcase
  end

  def delivery_on_must_not_precede_loading_on
    return if delivery_on.blank? || loading_on.blank? || delivery_on >= loading_on

    errors.add(:delivery_on, :before_loading_on)
  end

  def customer_must_be_selectable
    return if customer_code.blank? || customer

    errors.add(:customer_code, :invalid)
  end

  def axles_and_body_type_must_be_known
    errors.add(:axles, :inclusion) unless (axles - CargoShipment::AXLE_OPTIONS).empty?
    errors.add(:body_type, :inclusion) unless (body_type - CargoShipment::BODY_TYPES).empty?
  end

  def weight_tons_must_be_positive
    return if weight_tons.blank? || weight_tons_value&.positive?

    errors.add(:weight_tons, :greater_than, count: 0)
  end

  def origin_city_must_belong_to_tenant
    return if origin_city_id.blank? || origin_cities.exists?(origin_city_id)

    errors.add(:origin_city_id, :invalid)
  end

  def staff_must_be_selectable
    %i[negotiator_id operator_id].each do |name|
      employee_id = public_send(name)
      errors.add(name, :invalid) if employee_id.present? && !staff.exists?(employee_id)
    end
  end

  def freight_value_must_be_positive
    name = { 'per_ton' => :freight_rate, 'full' => :freight_total }[freight_rate_type]
    return if name.nil? || self.class.parse_cents(public_send(name))&.positive?

    errors.add(name, :greater_than, count: 0)
  end
end
