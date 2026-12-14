FactoryBot.define do
  factory :whatsapp_device, class: 'Whatsapp::Device' do
    user
    tenant { user.tenant }
    sequence(:external_id) { |n| "client-#{n}" }
    sequence(:api_token) { |n| "device-token-#{n}" }

    trait :disconnected do
      external_id { nil }
      api_token { nil }
    end
  end
end
