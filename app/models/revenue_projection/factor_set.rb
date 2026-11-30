module RevenueProjection
  class FactorSet
    class << self
      def for(tenant)
        new(Factor.where(tenant:), MonthFactor.where(tenant:))
      end
    end

    def initialize(factors, month_factors = [])
      @values = factors.to_h { |factor| [[factor.factor_type.to_sym, factor.wday], factor.value.to_f] }
      @month_values = month_factors.to_h { |factor| [factor.month, factor.value.to_f] }
    end

    def value(factor_type, wday = nil)
      values.fetch([factor_type.to_sym, wday]) { Factor::DEFAULTS.fetch(factor_type.to_sym) }
    end

    def bias(wday)
      value(:weekday_bias, wday)
    end

    def month_factor(date)
      month_values.fetch(date.prev_year.beginning_of_month, MonthFactor::DEFAULT)
    end

    def day_factor(day_type, date)
      factor = day_type.to_sym == :regular ? bias(date.wday) : value(day_type) * bias(date.wday)
      factor * month_factor(date)
    end

    def to_h
      Factor::DEFAULTS.keys.excluding(:weekday_bias).index_with { value(it) }
    end

    private

    attr_reader :values, :month_values
  end
end
