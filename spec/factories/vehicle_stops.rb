FactoryBot.define do
  factory :vehicle_stop do
    tenant
    plate { 'RHJ4E07' }
    arrived_at { 6.hours.ago }
    left_at { 2.hours.ago }
    last_seen_at { left_at || Time.current }
    address { 'Rua A, Ipatinga - MG' }
    latitude { -19.47 }
    longitude { -42.53 }

    trait :classified do
      kind_type { 'loading' }
      precision_type { 'address' }
      customer_name { 'USIMINAS' }
      city { 'Ipatinga' }
      state { 'MG' }
    end
  end
end
