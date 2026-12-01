module RevenueProjection
  class FactorSet
    class << self
      def for(tenant)
        new(Factor.where(tenant:))
      end
    end

    def initialize(factors)
      @values = factors.to_h { |factor| [[factor.factor_type.to_sym, factor.wday], factor.value.to_f] }
    end

    def value(factor_type, wday = nil)
      values.fetch([factor_type.to_sym, wday]) { Factor::DEFAULTS.fetch(factor_type.to_sym) }
    end

    def bias(wday)
      value(:weekday_bias, wday)
    end

    def day_factor(day_type, date)
      day_type.to_sym == :regular ? bias(date.wday) : value(day_type) * bias(date.wday)
    end

    def to_h
      Factor::DEFAULTS.keys.excluding(:weekday_bias).index_with { value(it) }
    end

    private

    attr_reader :values
  end
end
