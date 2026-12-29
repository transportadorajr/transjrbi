class AnticipationRate < ApplicationRecord
  include Sortable

  sortable :customer_group, -> { sort_text(CustomerGroup.arel_table[:name]) }
  sortable :valid_from, -> { arel_table[:valid_from] }

  belongs_to :tenant
  belongs_to :customer_group, inverse_of: :anticipation_rates
  has_many :freight_expenses, dependent: :delete_all, inverse_of: :anticipation_rate

  validates :valid_from, presence: true, uniqueness: { scope: %i[tenant_id customer_group_id] }
  validates :percentage, numericality: { greater_than_or_equal_to: 0, less_than: 100 }

  scope :by_customer_group, ->(customer_group_id) { where(customer_group_id:) }
  scope :in_force, -> {
    where(id: where(valid_from: ..Date.current).select(Arel.sql('DISTINCT ON (anticipation_rates.customer_group_id) anticipation_rates.id'))
      .reorder(:customer_group_id, valid_from: :desc))
  }

  class << self
    def for_date(rates, date)
      rates.select { |rate| rate.valid_from <= date }.max_by(&:valid_from)
    end
  end

  def scheduled?
    valid_from > Date.current
  end

  def amount_cents(base_cents)
    (base_cents.to_d * percentage / 100).round(0, BigDecimal::ROUND_HALF_UP).to_i
  end
end

# == Schema Information
#
# Table name: anticipation_rates
#
#  id                :bigint           not null, primary key
#  percentage        :decimal(8, 5)    not null
#  valid_from        :date             not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  customer_group_id :bigint           not null
#  tenant_id         :bigint           not null
#
# Indexes
#
#  index_anticipation_rates_on_customer_group_id  (customer_group_id)
#  index_anticipation_rates_on_validity           (tenant_id,customer_group_id,valid_from) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (customer_group_id => customer_groups.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
