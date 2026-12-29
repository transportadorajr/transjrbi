class AnticipationRateForm < BaseForm
  attribute :customer_group_id, :integer
  attribute :valid_from, :date
  attribute :percentage, :string

  validates :customer_group_id, :valid_from, presence: true
  validate :customer_group_must_belong_to_tenant
  validate :percentage_must_be_in_range
  validate :valid_from_must_be_unique

  attr_accessor :tenant
  attr_writer :anticipation_rate

  delegate :id, :persisted?, to: :anticipation_rate

  class << self
    def for_anticipation_rate(anticipation_rate)
      form = new(
        customer_group_id: anticipation_rate.customer_group_id,
        valid_from: anticipation_rate.valid_from,
        percentage: format_percentage(anticipation_rate.percentage),
        tenant: anticipation_rate.tenant,
      )
      form.anticipation_rate = anticipation_rate
      form
    end

    def format_percentage(percentage)
      ActiveSupport::NumberHelper.number_to_rounded(percentage, precision: 5, strip_insignificant_zeros: true, separator: ',', delimiter: '')
    end
  end

  def anticipation_rate
    @anticipation_rate ||= tenant.anticipation_rates.new
  end

  def customer_groups
    tenant.customer_groups.order(:name, :id)
  end

  def percentage_value
    text = percentage.to_s.strip
    text = text.delete('.').tr(',', '.') if text.include?(',')

    BigDecimal(text)
  rescue ArgumentError
    nil
  end

  def submit
    transaction { anticipation_rate.update!(customer_group_id:, valid_from:, percentage: percentage_value) }

    FreightExpenses::CalculateJob.perform_later(tenant.id)
  end

  private

  def customer_group_must_belong_to_tenant
    return if customer_group_id.blank? || tenant.customer_groups.exists?(customer_group_id)

    errors.add(:customer_group_id, :invalid)
  end

  def percentage_must_be_in_range
    return errors.add(:percentage, :blank) if percentage.blank?
    return if percentage_value&.finite? && percentage_value >= 0 && percentage_value.round(5) < 100

    errors.add(:percentage, :out_of_range)
  end

  def valid_from_must_be_unique
    return if valid_from.blank? || customer_group_id.blank?

    rates = tenant.anticipation_rates.where(customer_group_id:, valid_from:)
    rates = rates.where.not(id: anticipation_rate.id) if persisted?
    return unless rates.exists?

    errors.add(:valid_from, :taken)
  end
end
