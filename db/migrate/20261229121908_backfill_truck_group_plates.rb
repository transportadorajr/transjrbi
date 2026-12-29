class BackfillTruckGroupPlates < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      INSERT INTO truck_group_plates (truck_group_id, plate, created_at, updated_at)
      SELECT DISTINCT truck_groups.id, listed.plate, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM truck_groups
      CROSS JOIN LATERAL unnest(truck_groups.plates) AS listed(plate)
      WHERE NOT EXISTS (SELECT 1 FROM truck_group_plates WHERE truck_group_plates.truck_group_id = truck_groups.id)
    SQL
  end

  def down; end
end
