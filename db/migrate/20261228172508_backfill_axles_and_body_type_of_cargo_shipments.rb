class BackfillAxlesAndBodyTypeOfCargoShipments < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE cargo_shipments SET
        axles = ARRAY_REMOVE(ARRAY[
          CASE WHEN 'ls' = ANY(vehicle_type) THEN 6 END,
          CASE WHEN 'fourth_axle_low_side' = ANY(vehicle_type) THEN 7 END,
          CASE WHEN 'rodotrem' = ANY(vehicle_type) THEN 9 END
        ], NULL),
        body_type = ARRAY_REMOVE(ARRAY[
          CASE WHEN vehicle_type && ARRAY['sider', 'sider_low_side']::cargo_shipment_vehicle_type[] THEN 'sider' END,
          CASE WHEN vehicle_type && ARRAY['sider_low_side', 'fourth_axle_low_side']::cargo_shipment_vehicle_type[] THEN 'low_side' END
        ], NULL)::cargo_shipment_body_type[]
      WHERE vehicle_type <> '{}' AND axles = '{}' AND body_type = '{}'
    SQL
  end

  def down; end
end
