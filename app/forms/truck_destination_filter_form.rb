class TruckDestinationFilterForm < BaseForm
  DEFAULT_DAYS = 7
  MAXIMUM_DAYS = 31

  attribute :start_date, :date
  attribute :end_date, :date
  attribute :region, :string
  attribute :truck_group_id, :integer

  validate :end_date_must_be_within_the_limit

  def initialize(attributes = {})
    super

    self.start_date ||= Date.current
    self.end_date ||= start_date + (DEFAULT_DAYS - 1).days
  end

  def period
    start_date..end_date
  end

  def in_region(rows)
    region.present? ? rows.select { |row| row.region_key == region } : rows
  end

  private

  def end_date_must_be_within_the_limit
    if end_date < start_date
      errors.add(:end_date, :before_start_date)
    elsif end_date - start_date >= MAXIMUM_DAYS
      errors.add(:end_date, :period_too_long, count: MAXIMUM_DAYS)
    end
  end
end
