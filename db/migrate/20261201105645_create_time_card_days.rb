class CreateTimeCardDays < ActiveRecord::Migration[8.0]
  def change
    create_enum :time_card_day_status_type, %w[worked absence day_off holiday medical_certificate unrecorded]

    create_table :time_card_days do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :time_card, null: false, foreign_key: { on_delete: :cascade }
      t.references :employee, null: false, foreign_key: true, index: false
      t.date :date, null: false
      t.enum :status_type, enum_type: :time_card_day_status_type, null: false
      t.string :punches, array: true, null: false, default: []
      t.string :manual_punches, array: true, null: false, default: []
      t.integer :normal_minutes, null: false, default: 0
      t.integer :absence_minutes, null: false, default: 0
      t.integer :overtime_50_minutes, null: false, default: 0
      t.integer :overtime_100_minutes, null: false, default: 0
      t.integer :night_minutes, null: false, default: 0

      t.timestamps
    end

    add_index :time_card_days, %i[employee_id date], unique: true
  end
end
