class BackfillAtuaExpensesOdometerKm < ActiveRecord::Migration[8.1]
  def up
    execute <<~'SQL'.squish
      UPDATE atua_expenses
      SET odometer_km = readings.odometer_km, updated_at = NOW()
      FROM (
        SELECT id, REPLACE(
          SUBSTRING(description FROM '(?i)(?<![[:alpha:]])KM\s*[:.]?\s*(\d{1,3}(?:\.\d{3})+|\d+)(?![\d,])'), '.', ''
        )::numeric AS odometer_km
        FROM atua_expenses
      ) AS readings
      WHERE atua_expenses.id = readings.id
        AND readings.odometer_km BETWEEN 1000 AND 2000000
        AND atua_expenses.odometer_km IS DISTINCT FROM readings.odometer_km
    SQL
  end

  def down; end
end
