FactoryBot.define do
  factory :export_shipment do
    tenant
    sender_type { 'arcelor' }
    recipient_type { 'acindar_tablada' }
    product_type { 'wire_rod' }
    arrived_on { Date.current }
    weight_tons { 30 }
  end
end
