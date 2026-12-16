class CreateVehiclePositions < ActiveRecord::Migration[8.1]
  def change
    create_table :vehicle_positions do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.string :plate, null: false
      t.bigint :gerensat_vehicle_code
      t.datetime :recorded_at
      t.float :latitude
      t.float :longitude
      t.integer :speed
      t.string :ignition
      t.string :movement_status
      t.string :address
      t.string :reference
      t.bigint :gerensat_driver_code
      t.string :driver_name
      t.bigint :gerensat_trip_code
      t.datetime :estimated_arrival_at
      t.string :logistic_status
      t.bigint :remaining_distance_meters
      t.datetime :synced_at, null: false

      t.timestamps
    end

    add_index :vehicle_positions, %i[tenant_id plate], unique: true
  end
end
