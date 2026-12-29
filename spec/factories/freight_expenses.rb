FactoryBot.define do
  factory :freight_expense do
    tenant
    commission_rule { association :commission_rule, tenant: }
    transport_document { association :atua_transport_document, tenant: }
    kind_type { 'commission' }
    base_cents { 100_000 }
    icms_cents { 0 }
    percentage { BigDecimal('2.0') }
    amount_cents { 2_000 }
    calculated_at { Time.current }

    trait :tonnage do
      commission_rule { nil }
      tonnage_rate { association :tonnage_rate, tenant: }
      kind_type { 'tonnage' }
      base_cents { nil }
      percentage { nil }
      weight_tons { BigDecimal('32.5') }
      rate_cents { 1_257 }
      amount_cents { 40_853 }
    end

    trait :insurance do
      commission_rule { nil }
      insurance_rate { InsuranceRate.find_by(tenant:) || association(:insurance_rate, tenant:) }
      kind_type { 'insurance' }
      base_cents { 1_000_000 }
      percentage { BigDecimal('0.022') }
      iof_percentage { BigDecimal('0') }
      iof_cents { 0 }
      amount_cents { 220 }
    end

    trait :tarp_lining do
      commission_rule { nil }
      kind_type { 'tarp_lining' }
      base_cents { nil }
      percentage { nil }
      rate_cents { 5_500 }
      amount_cents { 5_500 }
    end

    trait :advance_icms do
      commission_rule { nil }
      kind_type { 'advance_icms' }
      base_cents { 120_000 }
      percentage { nil }
      amount_cents { 120_000 }
    end

    trait :third_party_freight do
      commission_rule { nil }
      kind_type { 'third_party_freight' }
      base_cents { 390_000 }
      percentage { nil }
      amount_cents { 113_067 }
    end

    trait :employer_inss do
      commission_rule { nil }
      kind_type { 'employer_inss' }
      base_cents { 9_508 }
      percentage { nil }
      amount_cents { 9_508 }
    end

    trait :anticipation do
      commission_rule { nil }
      anticipation_rate { AnticipationRate.find_by(tenant:) || association(:anticipation_rate, tenant:) }
      kind_type { 'anticipation' }
      base_cents { 1_000_000 }
      percentage { nil }
      anticipation_percentage { BigDecimal('1.23608') }
      amount_cents { 12_361 }
    end

    trait :fuel do
      commission_rule { nil }
      truck_group { tenant.truck_groups.first || association(:truck_group, tenant:) }
      kind_type { 'fuel' }
      base_cents { 1_000_000 }
      percentage { BigDecimal('35') }
      amount_cents { 350_000 }
    end
  end
end
