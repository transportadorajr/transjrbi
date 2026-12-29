FactoryBot.define do
  factory :anticipation_rate do
    tenant
    customer_group { association :customer_group, tenant: }
    valid_from { Date.new(2026, 1, 1) }
    percentage { BigDecimal('1.23608') }
  end
end
