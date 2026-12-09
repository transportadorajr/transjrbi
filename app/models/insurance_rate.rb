class InsuranceRate < ApplicationRecord
  include Sortable

  DEFAULT_INSURANCE_PERCENTAGE = BigDecimal('0.022')
  DEFAULT_INTERNATIONAL_INSURANCE_PERCENTAGE = BigDecimal('0.065')
  DEFAULT_IOF_PERCENTAGE = BigDecimal('7.38')
  DEFAULT_NATIONAL_IOF_PERCENTAGE = BigDecimal('0')

  sortable :valid_from

  belongs_to :tenant
  has_many :freight_expenses, dependent: :restrict_with_error, inverse_of: :insurance_rate

  before_destroy :hand_freight_expenses_to_previous_rate, prepend: true

  validates :valid_from, presence: true, uniqueness: { scope: :tenant_id }
  validates :insurance_percentage, :international_insurance_percentage, numericality: { greater_than: 0, less_than: 100 }
  validates :iof_percentage, :national_iof_percentage, numericality: { greater_than_or_equal_to: 0, less_than: 100 }

  scope :by_valid_from_start, ->(date) { where(valid_from: parse_date(date)..) }
  scope :by_valid_from_end, ->(date) { where(valid_from: ..parse_date(date)) }

  class << self
    def for_date(rates, date)
      rates.select { |rate| rate.valid_from <= date }.max_by(&:valid_from) || rates.min_by(&:valid_from)
    end

    def current(tenant)
      for_date(where(tenant:).to_a, Date.current)
    end

    def parse_date(value)
      Date.iso8601(value.to_s.strip)
    rescue Date::Error
      nil
    end
  end

  def first?
    !tenant.insurance_rates.exists?(valid_from: ...valid_from)
  end

  def scheduled?
    valid_from > Date.current
  end

  def insurance_cents(base_cents)
    percentage_of(base_cents, insurance_percentage)
  end

  def international_insurance_cents(base_cents)
    percentage_of(base_cents, international_insurance_percentage)
  end

  def iof_cents(insurance_cents)
    percentage_of(insurance_cents, iof_percentage)
  end

  def national_iof_cents(insurance_cents)
    percentage_of(insurance_cents, national_iof_percentage)
  end

  private

  def hand_freight_expenses_to_previous_rate
    if first?
      errors.add(:base, :first_rate)
      throw :abort
    end

    previous_rate = tenant.insurance_rates.where(valid_from: ...valid_from).order(valid_from: :desc).first
    freight_expenses.update_all(insurance_rate_id: previous_rate.id)
  end

  def percentage_of(cents, percentage)
    (cents.to_d * percentage / 100).round(0, BigDecimal::ROUND_HALF_UP).to_i
  end
end

# == Schema Information
#
# Table name: insurance_rates
#
#  id                                 :bigint           not null, primary key
#  insurance_percentage               :decimal(7, 4)    not null
#  international_insurance_percentage :decimal(7, 4)    not null
#  iof_percentage                     :decimal(7, 4)    not null
#  national_iof_percentage            :decimal(7, 4)    default(0.0), not null
#  valid_from                         :date             not null
#  created_at                         :datetime         not null
#  updated_at                         :datetime         not null
#  tenant_id                          :bigint           not null
#
# Indexes
#
#  index_insurance_rates_on_tenant_id_and_valid_from  (tenant_id,valid_from) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
