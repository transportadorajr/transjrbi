class BackfillVehicleComponentChanges < ActiveRecord::Migration[8.1]
  def up
    Tenant.find_each { |tenant| VehicleComponentChanges::BackfillCommand.call(tenant) }
  end

  def down; end
end
