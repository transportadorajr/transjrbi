FactoryBot.define do
  factory :copilot_contact, class: 'Copilot::Contact' do
    tenant
    name { 'Maria Souza' }
    sequence(:phone) { |n| "55119#{80_000_000 + n}" }
    profile_type { 'administrative' }

    trait :driver do
      profile_type { 'driver' }
      driver { association(:driver, tenant:) }
    end
  end
end
