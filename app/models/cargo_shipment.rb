class CargoShipment < ApplicationRecord
  include Sortable
  include Exportable
  include SameTenant

  STATUSES = %i[open forwarded canceled].freeze
  AXLE_OPTIONS = [5, 6, 7, 9].freeze
  BODY_TYPES = %w[sider low_side].freeze
  FREIGHT_RATE_TYPES = %i[per_ton full].freeze
  FREIGHT_COLUMNS = %w[freight_rate_type freight_rate_cents freight_total_cents].freeze
  RESCHEDULABLE_ATTRIBUTES = %w[loading_on delivery_on].freeze
  UNTRACKED_COLUMNS = %w[id tenant_id created_by_id created_at updated_at].freeze
  DAYS_WITHOUT_DELIVERY_DATE = 3.days
  DELIVERY_TIME_FORMAT = /\A([01]\d|2[0-3]):[0-5]\d\z/
  PLATE_FORMAT = /\A[A-Z]{3}\d[A-Z\d]\d{2}\z/

  self.ignored_columns += %w[truck_group_id vehicle_type]

  has_paper_trail versions: { class_name: 'CargoShipmentVersion' }, on: %i[create update], ignore: UNTRACKED_COLUMNS,
                  meta: { tenant_id: :tenant_id, change_reason_type: :change_reason_type, change_reason_note: :change_reason_note }

  attr_reader :change_reason_type, :change_reason_note

  export_field(:origin_city) { |shipment| shipment.origin_city.name }
  export_field(:employee) { |shipment| shipment.employee&.name }
  export_field(:status) { |shipment| I18n.t(shipment.status, scope: 'cargo_shipments.statuses') }
  export_field(:customer_code) { |shipment| shipment.customer&.document }
  export_field(:axles) { |shipment| shipment.axles.join(', ') }
  export_field(:body_type) { |shipment| shipment.body_type_names.join(', ') }
  export_field(:negotiator) { |shipment| shipment.negotiator&.name }
  export_field(:operator) { |shipment| shipment.operator&.name }
  export_field(:created_by) { |shipment| shipment.created_by&.name }

  sortable :loading_on
  sortable :customer_name

  belongs_to :tenant
  belongs_to :origin_city, class_name: 'City', inverse_of: :cargo_shipments
  belongs_to :employee, optional: true, inverse_of: :cargo_shipments
  belongs_to :negotiator, class_name: 'Employee', optional: true, inverse_of: :negotiated_cargo_shipments
  belongs_to :operator, class_name: 'Employee', optional: true, inverse_of: :operated_cargo_shipments
  belongs_to :created_by, class_name: 'User', optional: true, inverse_of: :created_cargo_shipments
  belongs_to :customer, class_name: 'Atua::Customer', foreign_key: %i[tenant_id customer_code], primary_key: %i[tenant_id code],
                        optional: true, inverse_of: false

  time_based_flag :prioritized, scheduled: false
  time_based_flag :canceled, scheduled: false

  enum :freight_rate_type, FREIGHT_RATE_TYPES.index_with(&:to_s), prefix: :freight, validate: { allow_nil: true }

  monetize :freight_rate_cents, :freight_total_cents, allow_nil: true

  before_validation :calculate_freight_total, if: :freight_per_ton?

  validates :customer_name, :loading_on, presence: true
  validates :destination_state, format: { with: /\A[A-Z]{2}\z/ }
  validates :weight_tons, numericality: { greater_than: 0 }, allow_nil: true
  validates :delivery_time, format: { with: DELIVERY_TIME_FORMAT }, allow_nil: true
  validates :plate, :trailer_plate, format: { with: PLATE_FORMAT }, allow_nil: true
  validates_same_tenant :employee, :negotiator, :operator, :created_by
  validate :axles_must_be_known, :body_type_must_be_known

  scope :by_customer_name, ->(name) { where(arel_table[:customer_name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :by_order_number, ->(number) { where(arel_table[:order_number].matches("%#{sanitize_sql_like(number.squish)}%")) }
  scope :loading_from, ->(date) { (date = parse_date(date)) ? where(loading_on: date..) : all }
  scope :loading_until, ->(date) { (date = parse_date(date)) ? where(loading_on: ..date) : all }
  scope :by_origin_macro_region, ->(macro_region_id) { where(origin_city: City.by_macro_region(macro_region_id)) }
  scope :by_negotiator, ->(employee_id) { where(negotiator_id: employee_id) }
  scope :by_operator, ->(employee_id) { where(operator_id: employee_id) }
  scope :forwarded, -> { not_canceled.where.not(employee_id: nil).or(not_canceled.where.not(forwarding_note: nil)) }
  scope :open, -> { not_canceled.where(employee_id: nil, forwarding_note: nil) }
  scope :by_status, ->(status) {
    case status.to_s
    when 'open' then open
    when 'forwarded' then forwarded
    when 'canceled' then canceled
    else all
    end
  }

  class << self
    def statuses
      STATUSES.index_by { |status| I18n.t(status, scope: 'cargo_shipments.statuses') }
    end

    def body_type_options
      BODY_TYPES.map { |type| [body_type_name(type), type] }
    end

    def body_type_name(type)
      I18n.t(type, scope: 'enums.cargo_shipment.body_type')
    end

    def delivery_time_label(value)
      value&.tr(':', 'h')
    end

    def staff_of(tenant)
      shipments = tenant.cargo_shipments
      listed = tenant.employees.where(id: shipments.select(:negotiator_id)).or(tenant.employees.where(id: shipments.select(:operator_id)))

      tenant.employees.cargo_shipment_staff.or(listed).order(:name, :id)
    end

    def parse_date(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      nil
    end
  end

  def status
    if canceled? then :canceled
    elsif forwarded? then :forwarded
    else :open
    end
  end

  def forwarded?
    employee_id.present? || forwarding_note.present?
  end

  def in_progress?
    (delivery_on || (loading_on + DAYS_WITHOUT_DELIVERY_DATE)) >= Date.current
  end

  def driver_unreachable?
    employee.present? && !employee.third_party_driver? && in_progress? && (Evolution::Instance.disconnected?(tenant) || employee.whatsapp_contacts.empty?)
  end

  def body_type_names
    body_type.map { |type| self.class.body_type_name(type) }
  end

  def overwrites?(attributes)
    attributes.any? do |name, value|
      stored = public_send(name)

      stored.present? && comparable(stored) != comparable(self.class.type_for_attribute(name).cast(value))
    end
  end

  def update_with_reason!(attributes, reason_type:, reason_note: nil)
    @change_reason_type = reason_type
    @change_reason_note = reason_note

    update!(attributes)
  ensure
    @change_reason_type = nil
    @change_reason_note = nil
  end

  def validate_cancel(reason_type:, reason_note: nil)
    if canceled?
      errors.add(:base, :already_canceled, message: I18n.t('cargo_shipments.errors.already_canceled'))
      return
    end

    update_with_reason!({ canceled: true }, reason_type:, reason_note:)
  end

  def validate_reopen
    unless canceled?
      errors.add(:base, :not_canceled, message: I18n.t('cargo_shipments.errors.not_canceled'))
      return
    end

    update!(canceled: false)
  end

  private

  def comparable(value)
    case value
    when String then value.gsub("\r\n", "\n")
    when Array then value.sort
    else value
    end
  end

  def calculate_freight_total
    self.freight_total_cents = weight_tons && freight_rate_cents &&
      (weight_tons * freight_rate_cents).round(0, BigDecimal::ROUND_HALF_UP).to_i
  end

  def axles_must_be_known
    errors.add(:axles, :inclusion) unless (axles - AXLE_OPTIONS).empty?
  end

  def body_type_must_be_known
    errors.add(:body_type, :inclusion) unless (body_type - BODY_TYPES).empty?
  end
end

# == Schema Information
#
# Table name: cargo_shipments
#
#  id                      :bigint           not null, primary key
#  axles                   :integer          default([]), not null, is an Array
#  body_type               :enum             default([]), not null, is an Array
#  canceled_at             :datetime
#  customer_code           :bigint
#  customer_name           :string           not null
#  delivery_on             :date
#  delivery_time           :string
#  destination_city        :string
#  destination_state       :string           not null
#  forwarding_note         :string
#  freight_rate_cents      :bigint
#  freight_rate_type       :enum
#  freight_total_cents     :bigint
#  loading_on              :date             not null
#  notes                   :text
#  order_number            :string
#  plate                   :string
#  prioritized_at          :datetime
#  recipient_name          :string
#  sender_name             :string
#  trailer_plate           :string
#  unloading_contact_name  :string
#  unloading_contact_phone :string
#  weight_tons             :decimal(10, 3)
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  created_by_id           :bigint
#  employee_id             :bigint
#  negotiator_id           :bigint
#  operator_id             :bigint
#  origin_city_id          :bigint           not null
#  tenant_id               :bigint           not null
#
# Indexes
#
#  index_cargo_shipments_on_created_by_id                (created_by_id)
#  index_cargo_shipments_on_employee_id                  (employee_id)
#  index_cargo_shipments_on_negotiator_id                (negotiator_id)
#  index_cargo_shipments_on_operator_id                  (operator_id)
#  index_cargo_shipments_on_origin_city_id               (origin_city_id)
#  index_cargo_shipments_on_tenant_id                    (tenant_id)
#  index_cargo_shipments_on_tenant_id_and_customer_code  (tenant_id,customer_code)
#  index_cargo_shipments_on_tenant_id_and_loading_on     (tenant_id,loading_on)
#  index_cargo_shipments_on_truck_group_id               (truck_group_id)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_id => users.id)
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (negotiator_id => employees.id)
#  fk_rails_...  (operator_id => employees.id)
#  fk_rails_...  (origin_city_id => cities.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (truck_group_id => truck_groups.id)
#
