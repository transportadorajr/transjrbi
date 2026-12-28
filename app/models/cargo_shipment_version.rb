class CargoShipmentVersion < ApplicationRecord
  include PaperTrail::VersionConcern

  EMPLOYEE_ATTRIBUTES = %w[employee_id negotiator_id operator_id].freeze

  belongs_to :tenant
  belongs_to :user, foreign_key: :whodunnit, optional: true, inverse_of: false

  before_create :record_names
  after_create_commit { CargoShipments::NotifyDriverCommand.call(self) }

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
#  id              :bigint           not null, primary key
#  event           :string           not null
#  item_type       :string           not null
#  object_changes  :jsonb            not null
#  reference_names :jsonb            not null
#  user_name       :string
#  whodunnit       :bigint
#  created_at      :datetime         not null
#  item_id         :bigint           not null
#  tenant_id       :bigint           not null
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
