module RevenueGoals
  class ReplicateMonthCommand
    COPIED_ATTRIBUTES = %w[target_type plate customer_group_id macro_region_id truck_group_id amount_cents].freeze

    class << self
      def call(tenant, month, except: [])
        new(tenant, month, except:).call
      end
    end

    def initialize(tenant, month, except: [])
      @tenant = tenant
      @month = month.to_date.beginning_of_month
      @except = Array(except).map(&:to_s)
    end

    def call
      RevenueGoal.transaction do
        sources.map { |source| tenant.revenue_goals.create!(**source.attributes.slice(*COPIED_ATTRIBUTES), month:) }
      end
    end

    private

    attr_reader :tenant, :month, :except

    def sources
      filled = tenant.revenue_goals.for_month(month).to_set(&:target_key)

      tenant.revenue_goals.for_month(month.prev_month).where.not(target_type: except).reject { |goal| filled.include?(goal.target_key) }
    end
  end
end
