class AddCustomerDeliveryAndVehicleTypesToCargoShipments < ActiveRecord::Migration[8.1]
  def change
    create_enum :cargo_shipment_vehicle_type, %w[sider sider_low_side fourth_axle_low_side rodotrem ls]

    change_table :cargo_shipments, bulk: true do |t|
      t.bigint :customer_code
      t.date :delivery_on
      t.enum :vehicle_types, enum_type: :cargo_shipment_vehicle_type, array: true, default: [], null: false
    end

    add_index :cargo_shipments, %i[tenant_id customer_code]
  end
end
