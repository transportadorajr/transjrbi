FactoryBot.define do
  factory :cargo_shipment do
    tenant
    origin_city { association :city, tenant:, name: 'Maringá', state: 'PR' }
    customer_name { 'CONSOLATA MARIALVA' }
    destination_city { 'São Paulo' }
    destination_state { 'SP' }
    loading_on { Date.current }
  end
end
