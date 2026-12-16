FactoryBot.define do
  factory :whatsapp_account, class: 'Whatsapp::Account' do
    tenant
    api_token { 'api-token' }
    webhook_token { 'webhook-token' }
    admin_token { 'admin-token' }
  end
end
