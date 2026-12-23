module Copilot
  class MetricsFilterForm < BaseForm
    PERIOD_PRESETS = %i[month last_month week last_week].freeze
    MAX_PERIOD = 1.year

    attribute :start_date, :date
    attribute :end_date, :date

    validates :start_date, :end_date, presence: true
    validate :end_date_must_not_precede_start_date, :period_must_fit_the_limit

    class << self
      delegate :preset_period, to: :FreightBillingFilterForm
    end

    def initialize(attributes = {})
      super

      apply_defaults
    end

    def period
      start_date..end_date
    end

    def filtered?
      period != self.class.preset_period(:month)
    end

    private

    def apply_defaults
      return if start_date || end_date

      month = self.class.preset_period(:month)
      self.start_date = month.first
      self.end_date = month.last
    end

    def end_date_must_not_precede_start_date
      return unless start_date && end_date && end_date < start_date

      errors.add(:end_date, :before_start_date)
    end

    def period_must_fit_the_limit
      return unless start_date && end_date && end_date >= start_date + MAX_PERIOD

      errors.add(:end_date, :period_too_long)
    end
  end
end
