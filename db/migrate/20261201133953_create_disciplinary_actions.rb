class CreateDisciplinaryActions < ActiveRecord::Migration[8.1]
  def change
    create_enum :disciplinary_action_kind_type, %w[verbal_warning written_warning suspension]

    create_table :disciplinary_actions do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :employee, null: false, foreign_key: true
      t.enum :kind_type, enum_type: :disciplinary_action_kind_type, null: false
      t.date :occurred_on, null: false
      t.text :reason, null: false
      t.text :notes
      t.integer :suspension_days
      t.date :suspension_start_on

      t.timestamps
    end

    add_index :disciplinary_actions, %i[tenant_id occurred_on]
  end
end
