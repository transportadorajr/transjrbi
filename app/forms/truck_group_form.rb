class TruckGroupForm < BaseForm
  attribute :name, :string
  attribute :axles, default: -> { [] }
  attribute :fuel_percentage, :string
  attribute :fuel_valid_month, :string, default: -> { Date.current.strftime('%Y-%m') }
  attribute :remaining_axles, :boolean, default: false
  attribute :active, :boolean, default: true

  before_validation :normalize_fields

  validates :name, presence: true
  validate :name_must_be_unique
  validate :axles_must_be_valid
  validate :axles_must_not_be_in_another_group
  validate :plate_periods_must_be_valid
  validate :remaining_axles_must_be_unique
  validates :fuel_percentage, presence: true
  validates :fuel_percentage, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_blank: true
  validate :fuel_valid_month_must_be_a_past_or_current_month

  attr_accessor :tenant
  attr_writer :truck_group, :plate_periods

  delegate :id, :persisted?, to: :truck_group

  class << self
    def for_truck_group(truck_group)
      form = new(name: truck_group.name, axles: truck_group.axles, fuel_percentage: format_percentage(truck_group.fuel_percentage),
                 remaining_axles: truck_group.remaining_axles, active: truck_group.activated?, tenant: truck_group.tenant)
      form.truck_group = truck_group
      periods = truck_group.plate_periods.sort_by { |period| [period.plate, period.started_on || Date.new(0)] }
      form.plate_periods = periods.map { |period| TruckGroupPlateForm.for_plate_period(period) }
      form
    end

    def format_percentage(percentage)
      ActiveSupport::NumberHelper.number_to_rounded(percentage, precision: 4, strip_insignificant_zeros: true,
                                                                separator: '.', delimiter: '')
    end
  end

  def truck_group
    @truck_group ||= tenant.truck_groups.new
  end

  def axle_list
    return [] if remaining_axles

    Array(axles).compact_blank.map(&:to_i).uniq.sort
  end

  def plate_periods
    @plate_periods ||= []
  end

  def plate_periods_attributes=(rows)
    rows = rows.to_h if rows.respond_to?(:permitted?)
    rows = rows.values if rows.is_a?(Hash)

    filled = Array(rows).map { |row| row.to_h.symbolize_keys }.reject { |row| row.except(:id).values.all?(&:blank?) }
    self.plate_periods = filled.map { |row| TruckGroupPlateForm.new(**row) }
  end

  def plate_period_rows
    plate_periods.presence || [new_plate_period]
  end

  def new_plate_period
    TruckGroupPlateForm.new
  end

  def listed_plate_periods
    remaining_axles ? [] : plate_periods
  end

  def fuel_valid_month_value
    TonnageRate.parse_month(fuel_valid_month) if fuel_valid_month.to_s.match?(/\A\d{4}-\d{2}\z/)
  end

  def submit
    transaction do
      truck_group.fuel_percentage = BigDecimal(fuel_percentage) unless persisted?
      assign_plate_periods
      truck_group.update!(name:, axles: axle_list, plates: current_plates, remaining_axles:, activated: active)
      truck_group.change_fuel_percentage(BigDecimal(fuel_percentage), fuel_valid_month_value)
    end

    FreightExpenses::CalculateFuelCommand.call(tenant)
  end

  private

  def assign_plate_periods
    kept_ids = listed_plate_periods.filter_map(&:id)
    existing = truck_group.plate_periods.to_a
    existing.each { |period| period.mark_for_destruction if kept_ids.exclude?(period.id) }

    listed_plate_periods.each do |row|
      period = existing.find { |record| record.id == row.id } || truck_group.plate_periods.build
      period.assign_attributes(row.period_attributes)
    end
  end

  def current_plates
    listed_plate_periods.reject(&:ended_on).map(&:plate).uniq.sort
  end

  def normalize_fields
    self.name = name.to_s.squish
  end

  def name_must_be_unique
    return if name.blank? || other_groups.where(name:).none?

    errors.add(:name, :taken)
  end

  def fuel_valid_month_must_be_a_past_or_current_month
    if fuel_valid_month_value.nil?
      errors.add(:fuel_valid_month, :invalid)
    elsif fuel_valid_month_value > Date.current
      errors.add(:fuel_valid_month, :future)
    end
  end

  def axles_must_be_valid
    return if remaining_axles

    if axle_list.empty?
      errors.add(:axles, :blank) if plate_periods.empty?
    elsif (axle_list - TruckGroup::AXLE_OPTIONS).any?
      errors.add(:axles, :inclusion)
    end
  end

  def axles_must_not_be_in_another_group
    return unless active

    taken = axle_list & other_groups.activated.pluck(:axles).flatten
    errors.add(:axles, :taken, axles: taken.to_sentence) if taken.any?
  end

  def plate_periods_must_be_valid
    valid_rows = listed_plate_periods.select(&:valid?)
    valid_rows.each_with_index do |row, index|
      row.errors.add(:plate, :overlapping) if overlapping?(row, valid_rows.first(index).map(&:plate_period))
      row.errors.add(:plate, :taken) if active && overlapping?(row, other_plate_periods)
    end

    add_plate_period_errors
  end

  def overlapping?(row, plate_periods)
    plate_periods.any? { |plate_period| plate_period.overlaps?(row.plate_period) }
  end

  def other_plate_periods
    @other_plate_periods ||= other_groups.activated.preload(:plate_periods).flat_map(&:plate_periods)
  end

  def add_plate_period_errors
    listed_plate_periods.each.with_index(1) do |row, position|
      next if row.errors.empty?

      errors.add(:base, :invalid_plate_period, position:, plate: row.plate, messages: row.errors.full_messages.to_sentence)
    end
  end

  def remaining_axles_must_be_unique
    return unless active && remaining_axles && other_groups.activated.exists?(remaining_axles: true)

    errors.add(:remaining_axles, :taken)
  end

  def other_groups
    persisted? ? tenant.truck_groups.where.not(id: truck_group.id) : tenant.truck_groups
  end
end
