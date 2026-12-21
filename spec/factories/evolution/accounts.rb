FactoryBot.define do
  factory :evolution_account, class: 'Evolution::Account' do
    tenant
    url { 'https://whatsapp.example.test' }
    api_key { 'global-api-key' }
    instance_name { 'copiloto-jr' }
    instance_token { 'instance-token' }
    webhook_token { 'webhook-token' }
  end
end
