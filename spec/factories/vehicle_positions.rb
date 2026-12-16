FactoryBot.define do
  factory :vehicle_position do
    tenant
    sequence(:plate) { |n| format('GPS%04d', n) }
    recorded_at { Time.current }
    address { 'BR-376, km 180, Mandaguari - PR' }
    synced_at { Time.current }
  end
end
