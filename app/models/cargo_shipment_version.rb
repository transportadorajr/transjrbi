class CargoShipmentVersion < ApplicationRecord
  include PaperTrail::VersionConcern

  EMPLOYEE_ATTRIBUTES = %w[employee_id negotiator_id operator_id].freeze
  CHANGE_REASON_TYPES = %i[customer_request board_request driver_request logistics_adjustment mechanical_problem previous_unloading_delay
                           appointment_change scheduling_error no_vehicle other].freeze

  belongs_to :tenant
  belongs_to :user, foreign_key: :whodunnit, optional: true, inverse_of: false

  enum :change_reason_type, CHANGE_REASON_TYPES.index_with(&:to_s), prefix: :reason, validate: { allow_nil: true }

  before_create :record_names
  after_create_commit { CargoShipments::NotifyDriverCommand.call(self) }

  scope :traceable, -> {
    where(event: 'update').where('jsonb_exists_any(object_changes, ARRAY[:names])', names: [*CargoShipment::RESCHEDULABLE_ATTRIBUTES, 'canceled_at'])
  }

  def readonly?
    persisted? || super
  end

  def rescheduled_attributes
    CargoShipment::RESCHEDULABLE_ATTRIBUTES.select { |name| object_changes[name]&.first.present? }
  end

  def cancellation?
    object_changes['canceled_at']&.last.present?
  end

  def change_reason
    return if change_reason_type.nil?
    return change_reason_type_name if change_reason_note.blank?

    I18n.t('cargo_shipments.change_reason.with_note', reason: change_reason_type_name, note: change_reason_note)
  end

  def reference_name(attribute, value)
    reference_names.dig(attribute, value.to_s)
  end

  private

  def record_names
    self.user_name = user&.name
    self.reference_names = [*EMPLOYEE_ATTRIBUTES, 'origin_city_id', 'customer_code'].index_with { |name| names_of(name) }.compact_blank
  end

  def names_of(attribute)
    values = Array(object_changes[attribute]).compact
    return if values.empty?

    case attribute
    when 'origin_city_id' then tenant.cities.where(id: values).to_h { |city| [city.id, "#{city.name} - #{city.state}"] }
    when 'customer_code' then tenant.atua_customers.where(code: values).pluck(:code, :document).to_h
    else tenant.employees.where(id: values).pluck(:id, :name).to_h
    end
  end
end

# == Schema Information
#
# Table name: cargo_shipment_versions
#
#  id                 :bigint           not null, primary key
#  change_reason_note :string
#  change_reason_type :enum
#  event              :string           not null
#  item_type          :string           not null
#  object_changes     :jsonb            not null
#  reference_names    :jsonb            not null
#  user_name          :string
#  whodunnit          :bigint
#  created_at         :datetime         not null
#  item_id            :bigint           not null
#  tenant_id          :bigint           not null
#
# Indexes
#
#  index_cargo_shipment_versions_on_item_type_and_item_id  (item_type,item_id)
#  index_cargo_shipment_versions_on_tenant_id              (tenant_id)
#  index_cargo_shipment_versions_on_whodunnit              (whodunnit)
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id) ON DELETE => cascade
#  fk_rails_...  (whodunnit => users.id) ON DELETE => nullify
#
