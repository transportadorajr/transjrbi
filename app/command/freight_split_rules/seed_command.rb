module FreightSplitRules
  class SeedCommand
    GROUP_NAME = 'USIMINAS'.freeze
    INTERNATIONAL_DRIVER_NAME = 'JECI FERREIRA DE SOUZA JUNIOR'.freeze
    RULE = {
      name: 'Usiminas x Ferrosider', origin_city: 'Ipatinga', origin_state: 'MG', recipient_terms: %w[FERROSIDER], rate_cents: 50_000,
      valid_month: Date.new(2026, 12, 1), international_plate: 'INT6R01', international_driver_name: INTERNATIONAL_DRIVER_NAME
    }.freeze

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      return if tenant.freight_split_rules.exists?

      group = tenant.customer_groups.for_name(GROUP_NAME)
      return if group.nil?

      rule = tenant.freight_split_rules.create!(customer_group: group, **RULE,
                                                international_driver_code: FreightSplitRule.driver_code_for(tenant, INTERNATIONAL_DRIVER_NAME))
      FreightSplits::CalculateCommand.call(tenant)
      rule
    end

    private

    attr_reader :tenant
  end
end
