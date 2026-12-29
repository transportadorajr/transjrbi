class FreightExpense < ApplicationRecord
  include Sortable
  include Exportable

  KINDS = %i[commission tonnage insurance tarp_lining fuel advance_icms third_party_freight anticipation employer_inss].freeze
  TAKER_GROUP_KINDS = %w[insurance fuel tarp_lining advance_icms third_party_freight anticipation employer_inss].freeze

  export_field(:transport_document) { |expense| expense.transport_document.number }
  export_field(:commission_rule) { |expense| expense.commission_rule&.name }
  export_field(:tonnage_rate) { |expense| expense.tonnage_rate&.name }
  export_field(:insurance_rate, :percentage) { |expense| expense.insurance_rate&.insurance_percentage }
  export_field(:anticipation_rate, :date) { |expense| expense.anticipation_rate&.valid_from }
  export_field(:truck_group) { |expense| expense.truck_group&.name }
  export_field(:transport_document_issued_at, :datetime) { |expense| expense.transport_document.issued_at }
  export_field(:taker_name) { |expense| expense.transport_document.taker_name }

  sortable :customer_name, -> { sort_text(Atua::TransportDocument.arel_table[:taker_name]) }

  belongs_to :tenant
  belongs_to :transport_document, class_name: 'Atua::TransportDocument', inverse_of: :freight_expenses
  belongs_to :commission_rule, optional: true, inverse_of: :freight_expenses
  belongs_to :tonnage_rate, optional: true, inverse_of: :freight_expenses
  belongs_to :insurance_rate, optional: true, inverse_of: :freight_expenses
  belongs_to :anticipation_rate, optional: true, inverse_of: :freight_expenses
  belongs_to :truck_group, optional: true, inverse_of: :freight_expenses

  enum :kind_type, KINDS.index_with(&:to_s), validate: true

  monetize :icms_cents, :iof_cents, :national_iof_cents, :international_insurance_cents, :amount_cents
  monetize :base_cents, :rate_cents, allow_nil: true

  validates :calculated_at, presence: true
  validates :commission_rule, :base_cents, :percentage, presence: true, if: :commission?
  validates :tonnage_rate, :weight_tons, :rate_cents, presence: true, if: :tonnage?
  validates :insurance_rate, :base_cents, :percentage, :iof_percentage, presence: true, if: :insurance?
  validates :rate_cents, presence: true, if: :tarp_lining?
  validates :truck_group, :base_cents, :percentage, presence: true, if: :fuel?
  validates :base_cents, presence: true, if: :advance_icms?
  validates :base_cents, presence: true, if: :third_party_freight?
  validates :anticipation_rate, :base_cents, :anticipation_percentage, presence: true, if: :anticipation?
  validates :base_cents, presence: true, if: :employer_inss?
  validates :kind_type, uniqueness: { scope: :transport_document_id }

  scope :by_period, ->(start_date, end_date) {
    where(transport_document_id: Atua::TransportDocument.by_period(start_date, end_date).select(:id))
  }
  scope :by_period_start, ->(date) { by_period(date, nil) }
  scope :by_period_end, ->(date) { by_period(nil, date) }
  scope :by_transport_document_number, ->(number) { joins(:transport_document).merge(Atua::TransportDocument.by_number(number)) }
  scope :by_customer_group, ->(customer_group_id) {
    where(commission_rule_id: CommissionRule.where(customer_group_id:).select(:id))
      .or(where(tonnage_rate_id: TonnageRate.where(customer_group_id:).select(:id)))
      .or(where(kind_type: TAKER_GROUP_KINDS).where(transport_document_id: Atua::TransportDocument.joins(:taker)
        .where(atua_customers: { customer_group_id: }).select(:id)))
  }
  scope :by_kind, ->(kind) { where(kind_type: kind) }
  scope :by_truck_group, ->(truck_group_id) { where(truck_group_id:) }

  class << self
    def kinds
      KINDS.index_by { |kind| human_enum_name(:kind_type, kind) }
    end
  end

  def export_insurance?
    insurance? && international_insurance_cents.positive?
  end

  def national_iof?
    insurance? && national_iof_cents.positive?
  end

  def national_insurance
    amount - international_insurance_with_iof
  end

  def international_insurance_with_iof
    international_insurance + iof
  end
end

# == Schema Information
#
# Table name: freight_expenses
#
#  id                            :bigint           not null, primary key
#  amount_cents                  :bigint           not null
#  anticipation_percentage       :decimal(8, 5)
#  base_cents                    :bigint
#  calculated_at                 :datetime         not null
#  icms_cents                    :bigint           default(0), not null
#  international_insurance_cents :bigint           default(0), not null
#  international_percentage      :decimal(7, 4)
#  iof_cents                     :bigint           default(0), not null
#  iof_percentage                :decimal(7, 4)
#  kind_type                     :enum             not null
#  national_iof_cents            :bigint           default(0), not null
#  national_iof_percentage       :decimal(7, 4)
#  percentage                    :decimal(7, 4)
#  rate_cents                    :bigint
#  weight_tons                   :decimal(14, 3)
#  created_at                    :datetime         not null
#  updated_at                    :datetime         not null
#  anticipation_rate_id          :bigint
#  commission_rule_id            :bigint
#  insurance_rate_id             :bigint
#  tenant_id                     :bigint           not null
#  tonnage_rate_id               :bigint
#  transport_document_id         :bigint           not null
#  truck_group_id                :bigint
#
# Indexes
#
#  index_freight_expenses_on_anticipation_rate_id                 (anticipation_rate_id)
#  index_freight_expenses_on_commission_rule_id                   (commission_rule_id)
#  index_freight_expenses_on_insurance_rate_id                    (insurance_rate_id)
#  index_freight_expenses_on_tenant_id                            (tenant_id)
#  index_freight_expenses_on_tonnage_rate_id                      (tonnage_rate_id)
#  index_freight_expenses_on_transport_document_id_and_kind_type  (transport_document_id,kind_type) UNIQUE
#  index_freight_expenses_on_truck_group_id                       (truck_group_id)
#
# Foreign Keys
#
#  fk_rails_...  (anticipation_rate_id => anticipation_rates.id)
#  fk_rails_...  (commission_rule_id => commission_rules.id)
#  fk_rails_...  (insurance_rate_id => insurance_rates.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (tonnage_rate_id => tonnage_rates.id)
#  fk_rails_...  (transport_document_id => atua_transport_documents.id)
#  fk_rails_...  (truck_group_id => truck_groups.id)
#
