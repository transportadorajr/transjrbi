class AddAtuaExpenseToVehicleComponentChanges < ActiveRecord::Migration[8.1]
  def change
    add_reference :vehicle_component_changes, :atua_expense, foreign_key: { on_delete: :cascade }, index: { unique: true }
    add_column :vehicle_component_changes, :odometer_review_at, :datetime
  end
end
