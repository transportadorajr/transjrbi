FactoryBot.define do
  factory :whatsapp_message, class: 'Whatsapp::Message' do
    sequence(:external_id) { |n| "3EB0C767D26A1D8F#{n}" }
    sender { '5511999999999@s.whatsapp.net' }
    phone { '5511999999999' }
    sender_name { 'Maria' }
    content_type { 'conversation' }
    body { 'Olá!' }
    sent_at { Time.current }
    provider_type { 'river_whatsapp' }
    tenant { device&.tenant || association(:tenant) }

    trait :sent do
      direction_type { 'sent' }
      status_type { 'sent' }
      external_id { nil }
      sender { nil }
      sender_name { nil }
    end
  end
end
