class CreateVehicleComponentChanges < ActiveRecord::Migration[8.1]
  def change
    create_enum :vehicle_component_change_component_type, %w[oil battery arla_filter]

    create_table :vehicle_component_changes do |t|
      t.references :tenant, null: false, foreign_key: true
      t.string :plate, null: false
      t.enum :component_type, enum_type: :vehicle_component_change_component_type, null: false
      t.date :changed_on, null: false
      t.integer :odometer_km, null: false
      t.integer :interval_km, null: false
      t.text :notes
      t.references :created_by, foreign_key: { to_table: :users }

      t.timestamps
    end

    add_index :vehicle_component_changes, %i[tenant_id plate component_type changed_on]
  end
end
