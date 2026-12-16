class CreateCargoShipments < ActiveRecord::Migration[8.1]
  def change
    create_table :cargo_shipments do |t|
      t.references :tenant, null: false, foreign_key: true
      t.string :customer_name, null: false
      t.references :origin_city, null: false, foreign_key: { to_table: :cities }
      t.string :destination_city
      t.string :destination_state, null: false
      t.date :loading_on, null: false
      t.decimal :weight_tons, precision: 10, scale: 3
      t.references :truck_group, foreign_key: true
      t.references :employee, foreign_key: true
      t.string :forwarding_note
      t.text :notes
      t.datetime :prioritized_at
      t.datetime :canceled_at

      t.timestamps
    end

    add_index :cargo_shipments, %i[tenant_id loading_on]
  end
end
