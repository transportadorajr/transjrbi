FactoryBot.define do
  factory :revenue_projection_month_factor, class: 'RevenueProjection::MonthFactor' do
    tenant
    month { Date.new(2025, 12, 1) }
    value { 1.0 }
    observations_count { 0 }
    learned_at { Time.zone.local(2026, 11, 11, 6) }
  end
end
