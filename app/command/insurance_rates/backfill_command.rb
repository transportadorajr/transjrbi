module InsuranceRates
  class BackfillCommand
    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      existing = tenant.insurance_rates.order(:valid_from).first
      return existing if existing

      rate = tenant.insurance_rates.create!(
        valid_from: first_issue_date,
        insurance_percentage: InsuranceRate::DEFAULT_INSURANCE_PERCENTAGE,
        national_iof_percentage: InsuranceRate::DEFAULT_NATIONAL_IOF_PERCENTAGE,
        international_insurance_percentage: InsuranceRate::DEFAULT_INTERNATIONAL_INSURANCE_PERCENTAGE,
        iof_percentage: InsuranceRate::DEFAULT_IOF_PERCENTAGE,
      )
      FreightExpenses::CalculateInsuranceCommand.call(tenant)

      rate
    end

    private

    attr_reader :tenant

    def first_issue_date
      tenant.atua_transport_documents.minimum(:issued_at)&.in_time_zone&.to_date || Date.current
    end
  end
end
