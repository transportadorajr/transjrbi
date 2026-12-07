FactoryBot.define do
  factory :admin_ip_block, class: 'Admin::IpBlock' do
    sequence(:ip_range) { |n| "200.150.#{n % 250}.0/24" }
    last_ip { IPAddr.new(ip_range.to_s).to_range.first(26).last.to_s }
    requests_count { 51 }
    blocks_count { 1 }
    blocked_until { 1.hour.from_now }

    trait :expired do
      blocked_until { 1.minute.ago }
    end

    trait :unblocked do
      unblocked_at { 5.minutes.ago }
    end
  end
end
