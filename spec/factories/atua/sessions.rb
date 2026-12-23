FactoryBot.define do
  factory :atua_session, class: 'Atua::Session' do
    tenant
    base_url { 'http://localhost:4567/adm' }
    username { 'transjr' }
    cookies { { 'PHPSESSID' => 'stored123' }.to_json }
  end
end
