FactoryBot.define do
  factory :r2_account, class: 'R2::Account' do
    tenant
    account_id { '0123456789abcdef0123456789abcdef' }
    bucket { 'river-images' }
  end
end
