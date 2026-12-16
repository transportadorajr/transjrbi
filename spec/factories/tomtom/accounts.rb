FactoryBot.define do
  factory :tomtom_account, class: 'Tomtom::Account' do
    tenant
    api_key { 'tomtom-key' }
  end
end
