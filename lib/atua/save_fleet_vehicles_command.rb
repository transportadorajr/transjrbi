module Atua
  class SaveFleetVehiclesCommand < SaveReportCommand
    MODEL = Vehicle
    MAPPER = MapFleetVehiclesCommand
    UPDATE_SQL = <<~SQL.squish.freeze
      UPDATE atua_vehicles
      SET odometer_km = odometers.odometer_km, odometer_updated_at = :updated_at, updated_at = :updated_at
      FROM (VALUES %<values>s) AS odometers (code, odometer_km)
      WHERE atua_vehicles.tenant_id = :tenant_id
        AND atua_vehicles.code = odometers.code
        AND atua_vehicles.category = :category
        AND atua_vehicles.removed_from_atua_at IS NULL
    SQL

    def call
      odometers = map_records.select { |record| record[:code] && record[:odometer_km] }

      Result.new(inserted: 0, updated: update(odometers), removed: 0, warning: nil)
    end

    private

    def update(odometers)
      return 0 if odometers.empty?

      values = odometers.map { |record| model.sanitize_sql_array(['(?::bigint, ?::integer)', record[:code], record[:odometer_km]]) }.join(', ')
      sql = model.sanitize_sql_array(
        [format(UPDATE_SQL, values:), { updated_at: imported_at, tenant_id:, category: Vehicle::TRACTOR_CATEGORY }],
      )

      model.connection.exec_update(sql)
    end
  end
end
