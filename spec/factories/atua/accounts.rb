FactoryBot.define do
  factory :atua_account, class: 'Atua::Account' do
    tenant
    url { 'http://localhost:4567/adm' }
    username { 'transjr' }
    password { 'secret-password' }
  end
end
