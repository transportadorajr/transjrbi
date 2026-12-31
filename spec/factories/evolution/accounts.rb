FactoryBot.define do
  factory :evolution_account, class: 'Evolution::Account' do
    tenant
    url { 'https://whatsapp.example.test' }
    api_key { 'global-api-key' }
  end
end
