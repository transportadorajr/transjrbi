class FreightSplitRule < ApplicationRecord
  include Activatable
  include Sortable
  include Exportable

  RATE_TARGETS = %i[international fleet].freeze

  export_field(:customer_group) { |rule| rule.customer_group.name }

  sortable :name

  belongs_to :tenant
  belongs_to :customer_group, inverse_of: :freight_split_rules
  has_many :freight_splits, dependent: :delete_all, inverse_of: :freight_split_rule

  enum :rate_target_type, RATE_TARGETS.index_with(&:to_s), prefix: true, validate: true

  monetize :rate_cents

  validates :name, :origin_city, :origin_state, :valid_month, :international_plate, :international_driver_name, presence: true
  validates :rate_cents, numericality: { greater_than: 0 }

  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :by_customer_group, ->(customer_group_id) { where(customer_group_id:) }

  class << self
    def statuses
      {
        I18n.t('freight_split_rules.index.active') => :active,
        I18n.t('freight_split_rules.index.deactivated') => :deactivated,
      }
    end

    def driver_code_for(tenant, driver_name)
      tenant.atua_transport_documents.where(driver_name:).where.not(driver_code: nil).order(issued_at: :desc).pick(:driver_code)
    end
  end

  def series_key
    [customer_group_id, *TonnageRate.origin_key(origin_city, origin_state), compacted_recipient_terms.sort]
  end

  def serves?(customer_group_id, origin_city, origin_state, recipient_name)
    customer_group_id == self.customer_group_id && TonnageRate.origin_key(origin_city, origin_state) == origin_key &&
      serves_recipient?(recipient_name)
  end

  def serves_recipient?(name)
    compacted_name = CustomerGroup.compact(name)

    compacted_name.present? && compacted_recipient_terms.any? { |term| compacted_name.include?(term) }
  end

  def compacted_recipient_terms
    recipient_terms.map { |term| CustomerGroup.compact(term) }.compact_blank
  end

  def origin_key
    TonnageRate.origin_key(origin_city, origin_state)
  end

  def split_amounts(weight_tons, freight_cents)
    rated_cents = [amount_cents(weight_tons), freight_cents].min
    remaining_cents = freight_cents - rated_cents
    return { fleet_amount_cents: rated_cents, international_amount_cents: remaining_cents } if rate_target_type_fleet?

    { fleet_amount_cents: remaining_cents, international_amount_cents: rated_cents }
  end

  private

  def amount_cents(weight_tons)
    (weight_tons.to_d * rate_cents).round(0, BigDecimal::ROUND_HALF_UP).to_i
  end
end

# == Schema Information
#
# Table name: freight_split_rules
#
#  id                        :bigint           not null, primary key
#  activated_at              :datetime
#  international_driver_code :bigint
#  international_driver_name :string           not null
#  international_plate       :string           not null
#  name                      :string           not null
#  origin_city               :string           not null
#  origin_state              :string           not null
#  rate_cents                :bigint           not null
#  rate_target_type          :enum             default("international"), not null
#  recipient_terms           :string           default([]), not null, is an Array
#  valid_month               :date             not null
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  customer_group_id         :bigint           not null
#  tenant_id                 :bigint           not null
#
# Indexes
#
#  index_freight_split_rules_on_customer_group_id  (customer_group_id)
#  index_freight_split_rules_on_tenant_id          (tenant_id)
#
# Foreign Keys
#
#  fk_rails_...  (customer_group_id => customer_groups.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
