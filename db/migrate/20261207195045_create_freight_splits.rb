class CreateFreightSplits < ActiveRecord::Migration[8.1]
  def change
    create_table :freight_splits do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :transport_document, null: false, foreign_key: { to_table: :atua_transport_documents }, index: { unique: true }
      t.references :freight_split_rule, null: false, foreign_key: true
      t.decimal :weight_tons, precision: 14, scale: 3, null: false
      t.bigint :rate_cents, null: false
      t.bigint :fleet_amount_cents, null: false
      t.bigint :international_amount_cents, null: false
      t.string :international_plate, null: false
      t.bigint :international_driver_code
      t.string :international_driver_name, null: false
      t.datetime :calculated_at, null: false

      t.timestamps
    end

    add_index :freight_splits, %i[tenant_id international_plate]
  end
end
