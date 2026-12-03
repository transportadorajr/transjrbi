class AddFleetVehiclesToAtuaImportReportType < ActiveRecord::Migration[8.1]
  def up
    add_enum_value :atua_import_report_type, 'fleet_vehicles', after: 'vehicles'
  end

  def down
    execute "DELETE FROM atua_imports WHERE report_type = 'fleet_vehicles'"
  end
end
