class CreateVehicleStops < ActiveRecord::Migration[8.1]
  def change
    create_enum :vehicle_stop_kind_type, %w[loading unloading]
    create_enum :vehicle_stop_precision_type, %w[address city]
    create_enum :vehicle_stop_source_type, %w[tracker manual]

    create_table :vehicle_stops do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.string :plate, null: false
      t.datetime :arrived_at, null: false
      t.datetime :last_seen_at, null: false
      t.datetime :left_at
      t.float :latitude
      t.float :longitude
      t.string :address
      t.enum :source_type, enum_type: :vehicle_stop_source_type, null: false, default: 'tracker'
      t.enum :kind_type, enum_type: :vehicle_stop_kind_type
      t.enum :precision_type, enum_type: :vehicle_stop_precision_type
      t.string :customer_name
      t.string :city
      t.string :state
      t.bigint :manifest_code
      t.references :adjusted_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :adjusted_at

      t.timestamps
    end

    add_index :vehicle_stops, %i[tenant_id plate], unique: true, where: 'left_at IS NULL', name: 'index_vehicle_stops_on_ongoing_plate'
    add_index :vehicle_stops, %i[tenant_id plate arrived_at]
    add_index :vehicle_stops, %i[tenant_id arrived_at]
  end
end
