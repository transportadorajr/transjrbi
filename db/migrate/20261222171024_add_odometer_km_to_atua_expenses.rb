class AddOdometerKmToAtuaExpenses < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_expenses, :odometer_km, :integer
  end
end
