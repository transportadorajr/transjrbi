class CargoShipment < ApplicationRecord
  include Sortable
  include Exportable

  STATUSES = %i[open forwarded canceled].freeze
  VEHICLE_TYPES = %w[sider sider_low_side fourth_axle_low_side rodotrem ls].freeze

  export_field(:origin_city) { |shipment| shipment.origin_city.name }
  export_field(:truck_group) { |shipment| shipment.truck_group&.name }
  export_field(:employee) { |shipment| shipment.employee&.name }
  export_field(:status) { |shipment| I18n.t(shipment.status, scope: 'cargo_shipments.statuses') }
  export_field(:customer_code) { |shipment| shipment.customer&.document }
  export_field(:vehicle_types) { |shipment| shipment.vehicle_type_names.join(', ') }

  sortable :loading_on
  sortable :customer_name

  belongs_to :tenant
  belongs_to :origin_city, class_name: 'City', inverse_of: :cargo_shipments
  belongs_to :truck_group, optional: true, inverse_of: :cargo_shipments
  belongs_to :employee, optional: true, inverse_of: :cargo_shipments
  belongs_to :customer, class_name: 'Atua::Customer', foreign_key: %i[tenant_id customer_code], primary_key: %i[tenant_id code],
                        optional: true, inverse_of: false

  time_based_flag :prioritized, scheduled: false
  time_based_flag :canceled, scheduled: false

  validates :customer_name, :loading_on, presence: true
  validates :destination_state, format: { with: /\A[A-Z]{2}\z/ }
  validates :weight_tons, numericality: { greater_than: 0 }, allow_nil: true
  validate :vehicle_types_must_be_known

  scope :by_customer_name, ->(name) { where(arel_table[:customer_name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :loading_from, ->(date) { (date = parse_date(date)) ? where(loading_on: date..) : all }
  scope :loading_until, ->(date) { (date = parse_date(date)) ? where(loading_on: ..date) : all }
  scope :by_origin_macro_region, ->(macro_region_id) { where(origin_city: City.by_macro_region(macro_region_id)) }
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

    def vehicle_type_options
      VEHICLE_TYPES.map { |type| [vehicle_type_name(type), type] }
    end

    def vehicle_type_name(type)
      I18n.t(type, scope: 'enums.cargo_shipment.vehicle_types')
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

  def vehicle_type_names
    vehicle_types.map { |type| self.class.vehicle_type_name(type) }
  end

  def validate_cancel
    if canceled?
      errors.add(:base, :already_canceled, message: I18n.t('cargo_shipments.errors.already_canceled'))
      return
    end

    update!(canceled: true)
  end

  def validate_reopen
    unless canceled?
      errors.add(:base, :not_canceled, message: I18n.t('cargo_shipments.errors.not_canceled'))
      return
    end

    update!(canceled: false)
  end

  private

  def vehicle_types_must_be_known
    return if (vehicle_types - VEHICLE_TYPES).empty?

    errors.add(:vehicle_types, :inclusion)
  end
end

# == Schema Information
#
# Table name: cargo_shipments
#
#  id                :bigint           not null, primary key
#  canceled_at       :datetime
#  customer_code     :bigint
#  customer_name     :string           not null
#  delivery_on       :date
#  destination_city  :string
#  destination_state :string           not null
#  forwarding_note   :string
#  loading_on        :date             not null
#  notes             :text
#  prioritized_at    :datetime
#  vehicle_types     :enum             default([]), not null, is an Array
#  weight_tons       :decimal(10, 3)
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  employee_id       :bigint
#  origin_city_id    :bigint           not null
#  tenant_id         :bigint           not null
#  truck_group_id    :bigint
#
# Indexes
#
#  index_cargo_shipments_on_employee_id                  (employee_id)
#  index_cargo_shipments_on_origin_city_id               (origin_city_id)
#  index_cargo_shipments_on_tenant_id                    (tenant_id)
#  index_cargo_shipments_on_tenant_id_and_customer_code  (tenant_id,customer_code)
#  index_cargo_shipments_on_tenant_id_and_loading_on     (tenant_id,loading_on)
#  index_cargo_shipments_on_truck_group_id               (truck_group_id)
#
# Foreign Keys
#
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (origin_city_id => cities.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (truck_group_id => truck_groups.id)
#
