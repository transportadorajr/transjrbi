class AddFreightForwardingAndTraceabilityToCargoShipments < ActiveRecord::Migration[8.1]
  def change
    create_enum :cargo_shipment_body_type, %w[sider low_side]
    create_enum :cargo_shipment_freight_rate_type, %w[per_ton full]

    change_table :cargo_shipments, bulk: true do |t|
      t.string :delivery_time
      t.string :recipient_name
      t.string :unloading_contact_name
      t.string :unloading_contact_phone
      t.integer :axles, array: true, default: [], null: false
      t.enum :body_type, enum_type: :cargo_shipment_body_type, array: true, default: [], null: false
      t.enum :freight_rate_type, enum_type: :cargo_shipment_freight_rate_type
      t.bigint :freight_rate_cents
      t.bigint :freight_total_cents
      t.string :plate
      t.references :negotiator, foreign_key: { to_table: :employees }
      t.references :operator, foreign_key: { to_table: :employees }
      t.references :created_by, foreign_key: { to_table: :users }
    end
  end
end
