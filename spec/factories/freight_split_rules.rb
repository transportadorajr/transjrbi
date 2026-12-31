FactoryBot.define do
  factory :freight_split_rule do
    tenant
    customer_group { association :customer_group, tenant: }
    name { 'Usiminas x Ferrosider' }
    origin_city { 'Ipatinga' }
    origin_state { 'MG' }
    recipient_terms { %w[FERROSIDER] }
    rate_cents { 50_000 }
    rate_target_type { 'international' }
    valid_month { Date.new(2026, 12, 1) }
    international_plate { 'INT6R01' }
    international_driver_code { 3 }
    international_driver_name { 'JECI FERREIRA DE SOUZA JUNIOR' }
    activated_at { Time.current }
  end
end
