FactoryBot.define do
  factory :open_ai_account, class: 'OpenAi::Account' do
    tenant
    api_key { 'open-ai-key' }
  end
end
