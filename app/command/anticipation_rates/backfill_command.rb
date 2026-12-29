module AnticipationRates
  class BackfillCommand
    GROUP_NAME = 'USIMINAS'.freeze
    PERCENTAGE = BigDecimal('1.23608')

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      group = tenant.customer_groups.find_by(name: GROUP_NAME)
      return unless group

      existing = tenant.anticipation_rates.by_customer_group(group.id).order(:valid_from).first
      return existing if existing

      rate = tenant.anticipation_rates.create!(customer_group: group, valid_from: first_issue_date, percentage: PERCENTAGE)
      FreightExpenses::CalculateAnticipationCommand.call(tenant)

      rate
    end

    private

    attr_reader :tenant

    def first_issue_date
      tenant.atua_transport_documents.minimum(:issued_at)&.in_time_zone&.to_date || Date.current
    end
  end
end
