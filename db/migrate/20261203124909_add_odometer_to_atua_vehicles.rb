class AddOdometerToAtuaVehicles < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_vehicles, :odometer_km, :integer
    add_column :atua_vehicles, :odometer_updated_at, :datetime
  end
end
