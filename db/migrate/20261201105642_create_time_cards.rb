class CreateTimeCards < ActiveRecord::Migration[8.0]
  def change
    create_table :time_cards do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :employee, null: false, foreign_key: true
      t.date :start_on, null: false
      t.date :end_on, null: false
      t.integer :normal_minutes, null: false, default: 0
      t.integer :absence_minutes, null: false, default: 0
      t.integer :overtime_50_minutes, null: false, default: 0
      t.integer :overtime_100_minutes, null: false, default: 0
      t.integer :night_minutes, null: false, default: 0

      t.timestamps
    end

    add_index :time_cards, %i[employee_id start_on], unique: true
    add_index :time_cards, %i[tenant_id start_on]
  end
end
