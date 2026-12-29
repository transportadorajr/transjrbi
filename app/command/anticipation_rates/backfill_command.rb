module AnticipationRates
  class BackfillCommand
    PERCENTAGES = { 'USIMINAS' => BigDecimal('1.23608'), 'GERDAU' => BigDecimal('1.3') }.freeze

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      groups = tenant.customer_groups.where(name: PERCENTAGES.keys).where.not(id: tenant.anticipation_rates.select(:customer_group_id))
      created = groups.order(:name).map do |customer_group|
        tenant.anticipation_rates.create!(customer_group:, valid_from: first_issue_date, percentage: PERCENTAGES.fetch(customer_group.name))
      end
      FreightExpenses::CalculateAnticipationCommand.call(tenant) if created.any?

      created
    end

    private

    attr_reader :tenant

    def first_issue_date
      @first_issue_date ||= tenant.atua_transport_documents.minimum(:issued_at)&.in_time_zone&.to_date || Date.current
    end
  end
end
