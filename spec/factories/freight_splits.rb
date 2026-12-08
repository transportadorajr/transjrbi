FactoryBot.define do
  factory :freight_split do
    tenant
    transport_document { association :atua_transport_document, tenant: }
    freight_split_rule { association :freight_split_rule, tenant: }
    weight_tons { BigDecimal('30') }
    rate_cents { 50_000 }
    fleet_amount_cents { 1_500_000 }
    international_amount_cents { 1_800_000 }
    international_plate { 'INT6R01' }
    international_driver_code { 3 }
    international_driver_name { 'JECI FERREIRA DE SOUZA JUNIOR' }
    calculated_at { Time.current }
  end
end
