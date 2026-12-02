FactoryBot.define do
  factory :vehicle_component_change do
    tenant
    plate { 'RHJ4E07' }
    component_type { :oil }
    changed_on { Date.current }
    odometer_km { 400_000 }
    interval_km { 40_000 }
  end
end
