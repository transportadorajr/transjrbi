FactoryBot.define do
  factory :evolution_instance, class: 'Evolution::Instance' do
    transient do
      url { 'https://whatsapp.example.test' }
      api_key { 'global-api-key' }
    end

    tenant
    name { 'Copiloto JR' }
    instance_name { 'copiloto-jr' }
    mode_type { 'copilot' }
    default_at { Time.current }
    instance_token { 'instance-token' }
    webhook_token { 'webhook-token' }

    before(:create) do |instance, evaluator|
      next if Evolution::Account.exists?(tenant: instance.tenant)

      create(:evolution_account, tenant: instance.tenant, url: evaluator.url, api_key: evaluator.api_key)
    end

    trait :team do
      name { 'Financeiro' }
      instance_name { 'financeiro' }
      mode_type { 'team' }
      default_at { nil }
      instance_token { 'team-token' }
      webhook_token { 'team-webhook-token' }
    end
  end
end
