class FreightSplitRuleForm < BaseForm
  attribute :customer_group_id, :integer
  attribute :name, :string
  attribute :origin_city, :string
  attribute :origin_state, :string
  attribute :recipient_terms, :string
  attribute :valid_month, :string
  attribute :rate, :string
  attribute :rate_target_type, :string, default: 'international'
  attribute :international_plate, :string
  attribute :international_driver_name, :string
  attribute :active, :boolean, default: true

  enum :rate_target_type, FreightSplitRule::RATE_TARGETS

  before_validation :normalize_fields

  validates :customer_group_id, :name, :origin_city, :origin_state, :recipient_terms, :valid_month, :rate_target_type,
            :international_plate, :international_driver_name, presence: true
  validates :rate_target_type, inclusion: { in: FreightSplitRule::RATE_TARGETS.map(&:to_s) }, allow_blank: true
  validates :origin_state, length: { is: 2 }, allow_blank: true
  validate :customer_group_must_belong_to_tenant
  validate :valid_month_must_be_a_month
  validate :rate_must_be_positive
  validate :series_must_be_unique_in_the_month

  attr_accessor :tenant
  attr_writer :freight_split_rule

  delegate :id, :persisted?, to: :freight_split_rule

  class << self
    def for_freight_split_rule(rule)
      form = new(
        customer_group_id: rule.customer_group_id, name: rule.name, origin_city: rule.origin_city, origin_state: rule.origin_state,
        recipient_terms: rule.recipient_terms.join("\n"), valid_month: rule.valid_month.strftime('%Y-%m'),
        rate: TonnageRateForm.format_rate(rule.rate_cents), rate_target_type: rule.rate_target_type, international_plate: rule.international_plate,
        international_driver_name: rule.international_driver_name, active: rule.activated?, tenant: rule.tenant
      )
      form.freight_split_rule = rule
      form
    end
  end

  def freight_split_rule
    @freight_split_rule ||= tenant.freight_split_rules.new
  end

  def customer_groups
    tenant.customer_groups.order(:name, :id)
  end

  def recipient_term_list
    recipient_terms.to_s.lines.map(&:squish).compact_blank.uniq { |term| CustomerGroup.compact(term) }
  end

  def valid_month_value
    TonnageRate.parse_month(valid_month) if valid_month.to_s.match?(/\A\d{4}-\d{2}\z/)
  end

  def rate_cents
    (BigDecimal(rate.to_s.strip.delete('.').tr(',', '.')) * 100).round(0, BigDecimal::ROUND_HALF_UP).to_i
  rescue ArgumentError
    nil
  end

  def submit
    transaction do
      freight_split_rule.update!(
        customer_group_id:, name:, origin_city:, origin_state:, recipient_terms: recipient_term_list, valid_month: valid_month_value,
        rate_cents:, rate_target_type:, international_plate:, international_driver_name:,
        international_driver_code: FreightSplitRule.driver_code_for(tenant, international_driver_name), activated: active
      )
    end

    FreightExpenses::CalculateJob.perform_later(tenant.id)
  end

  private

  def normalize_fields
    self.name = name.to_s.squish
    self.origin_city = origin_city.to_s.squish
    self.origin_state = origin_state.to_s.squish.upcase
    self.valid_month = valid_month.to_s.strip
    self.international_plate = Atua::TransportDocument.normalize_plate(international_plate)
    self.international_driver_name = international_driver_name.to_s.squish.upcase
  end

  def customer_group_must_belong_to_tenant
    return if customer_group_id.blank? || tenant.customer_groups.exists?(customer_group_id)

    errors.add(:customer_group_id, :invalid)
  end

  def valid_month_must_be_a_month
    return if valid_month.blank? || valid_month_value

    errors.add(:valid_month, :invalid)
  end

  def rate_must_be_positive
    return if rate_cents&.positive?

    errors.add(:rate, :greater_than, count: 0)
  end

  def series_must_be_unique_in_the_month
    return unless active && valid_month_value && recipient_term_list.any?

    taken = other_active_rules.where(valid_month: valid_month_value).any? do |rule|
      rule.origin_key == TonnageRate.origin_key(origin_city, origin_state) &&
        rule.compacted_recipient_terms.intersect?(recipient_term_list.map { |term| CustomerGroup.compact(term) })
    end
    errors.add(:recipient_terms, :taken) if taken
  end

  def other_active_rules
    rules = tenant.freight_split_rules.activated.where(customer_group_id:)
    persisted? ? rules.where.not(id: freight_split_rule.id) : rules
  end
end
