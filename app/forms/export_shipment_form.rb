class ExportShipmentForm < BaseForm
  SHIPMENT_ATTRIBUTES = %i[sender_type recipient_type product_type arrived_on departed_on plate trailer_plate employee_id].freeze
  MONEY_ATTRIBUTES = %i[argentine_toll customs_cost freight].freeze
  INVOICE_NUMBER_SEPARATOR = /[\s,;]+/
  INVOICE_NUMBER_WITH_THOUSANDS = /\A\d{1,3}(\.\d{3})+\z/
  INVOICE_NUMBER_FORMAT = /\A[1-9]\d{0,8}\z/

  attribute :sender_type, :string
  attribute :recipient_type, :string
  attribute :product_type, :string
  attribute :arrived_on, :date
  attribute :departed_on, :date
  attribute :weight_tons, :string
  attribute :national_invoice_numbers, :string
  attribute :plate, :string
  attribute :trailer_plate, :string
  attribute :employee_id, :integer
  attribute :argentine_toll, :string
  attribute :customs_cost, :string
  attribute :freight, :string

  before_validation :normalize_fields

  validates :sender_type, :recipient_type, :product_type, :arrived_on, :weight_tons, :national_invoice_numbers, presence: true
  validates :sender_type, inclusion: { in: ExportShipment.sender_types.keys }, allow_blank: true
  validates :recipient_type, inclusion: { in: ExportShipment.recipient_types.keys }, allow_blank: true
  validates :product_type, inclusion: { in: ExportShipment.product_types.keys }, allow_blank: true
  validates :plate, :trailer_plate, :employee_id, presence: true, if: :departed_on
  validate :weight_tons_must_be_positive
  validate :national_invoice_numbers_must_be_valid
  validate :departed_on_must_not_precede_arrived_on
  validate :vehicles_must_belong_to_the_fleet
  validate :employee_must_be_a_driver
  validate :money_values_must_be_valid

  attr_accessor :tenant, :user
  attr_writer :export_shipment

  delegate :id, :persisted?, to: :export_shipment

  class << self
    def for_export_shipment(shipment)
      new(**shipment.slice(*SHIPMENT_ATTRIBUTES).symbolize_keys, weight_tons: format_decimal(shipment.weight_tons),
                                                                 national_invoice_numbers: shipment.national_invoice_numbers.join(', '),
                                                                 argentine_toll: format_cents(shipment.argentine_toll_cents),
                                                                 customs_cost: format_cents(shipment.customs_cost_cents),
                                                                 freight: format_cents(shipment.freight_cents),
                                                                 tenant: shipment.tenant, export_shipment: shipment)
    end
  end

  def export_shipment
    @export_shipment ||= tenant.export_shipments.new(created_by: user)
  end

  def drivers
    tenant.employees.active_drivers.or(tenant.employees.where(id: export_shipment.employee_id)).order(:name, :id)
  end

  def plates
    selectable_plates(tenant.atua_vehicles.own_tractors, export_shipment.plate)
  end

  def trailer_plates
    selectable_plates(tenant.atua_vehicles.own_fleet.trailers, export_shipment.trailer_plate)
  end

  def argentina?
    ExportShipment.country_of(recipient_type) == :argentina
  end

  def submit
    export_shipment.update!(**attributes.symbolize_keys.slice(*SHIPMENT_ATTRIBUTES), weight_tons: weight_tons_value,
                                                                                     national_invoice_numbers: invoice_numbers, **money_attributes)
  end

  private

  def normalize_fields
    self.plate = Atua::Vehicle.normalize_plate(plate).presence
    self.trailer_plate = Atua::Vehicle.normalize_plate(trailer_plate).presence
    self.argentine_toll = nil unless argentina?
  end

  def selectable_plates(vehicles, stored_plate)
    (vehicles.active.pluck(:plate) | [stored_plate].compact).sort
  end

  def weight_tons_value
    self.class.parse_decimal(weight_tons)
  end

  def invoice_numbers
    national_invoice_numbers.to_s.split(INVOICE_NUMBER_SEPARATOR).compact_blank.map { |number| normalize_invoice_number(number) }.uniq
  end

  def normalize_invoice_number(number)
    number = number.delete('.') if number.match?(INVOICE_NUMBER_WITH_THOUSANDS)

    number.sub(/\A0+/, '')
  end

  def money_attributes
    MONEY_ATTRIBUTES.to_h { |name| [:"#{name}_cents", self.class.parse_cents(public_send(name))] }
  end

  def weight_tons_must_be_positive
    return if weight_tons.blank? || weight_tons_value&.positive?

    errors.add(:weight_tons, :greater_than, count: 0)
  end

  def national_invoice_numbers_must_be_valid
    return if national_invoice_numbers.blank?
    return if invoice_numbers.any? && invoice_numbers.all?(INVOICE_NUMBER_FORMAT)

    errors.add(:national_invoice_numbers, :invalid)
  end

  def departed_on_must_not_precede_arrived_on
    return if departed_on.blank? || arrived_on.blank? || departed_on >= arrived_on

    errors.add(:departed_on, :before_arrived_on)
  end

  def vehicles_must_belong_to_the_fleet
    errors.add(:plate, :invalid) if plate && plates.exclude?(plate)
    errors.add(:trailer_plate, :invalid) if trailer_plate && trailer_plates.exclude?(trailer_plate)
  end

  def employee_must_be_a_driver
    return if employee_id.blank? || drivers.exists?(employee_id)

    errors.add(:employee_id, :invalid)
  end

  def money_values_must_be_valid
    MONEY_ATTRIBUTES.each do |name|
      value = public_send(name)
      next if value.blank? || self.class.parse_cents(value)&.>=(0)

      errors.add(name, :greater_than_or_equal_to, count: 0)
    end
  end
end
