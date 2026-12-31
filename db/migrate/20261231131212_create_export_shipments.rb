class CreateExportShipments < ActiveRecord::Migration[8.1]
  def change
    create_enum :export_shipment_sender_type, %w[arcelor usiminas]
    create_enum :export_shipment_recipient_type, %w[acindar_tablada acindar_mercedes ferrosider aceros_py ferropar_py]
    create_enum :export_shipment_product_type, %w[wire_rod coil rebar palletized_wire angle_bar]

    create_table :export_shipments do |t|
      t.references :tenant, null: false, foreign_key: true
      t.enum :sender_type, enum_type: :export_shipment_sender_type, null: false
      t.enum :recipient_type, enum_type: :export_shipment_recipient_type, null: false
      t.enum :product_type, enum_type: :export_shipment_product_type, null: false
      t.date :arrived_on, null: false
      t.date :departed_on
      t.decimal :weight_tons, precision: 10, scale: 3, null: false
      t.string :plate
      t.string :trailer_plate
      t.references :employee, foreign_key: true
      t.bigint :argentine_toll_cents
      t.bigint :customs_cost_cents
      t.bigint :freight_cents
      t.datetime :canceled_at
      t.references :created_by, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :export_shipments, %i[tenant_id arrived_on]
  end
end
