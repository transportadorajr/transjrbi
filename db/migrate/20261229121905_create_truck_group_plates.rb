class CreateTruckGroupPlates < ActiveRecord::Migration[8.1]
  def change
    create_table :truck_group_plates do |t|
      t.references :truck_group, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :plate, null: false
      t.date :started_on
      t.date :ended_on

      t.timestamps
    end

    add_index :truck_group_plates, %i[truck_group_id plate]
  end
end
