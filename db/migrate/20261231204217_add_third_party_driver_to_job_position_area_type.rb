class AddThirdPartyDriverToJobPositionAreaType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :job_position_area_type, 'third_party_driver', if_not_exists: true
  end

  def down
    execute <<~SQL.squish
      UPDATE job_positions SET area_type = 'administrative' WHERE area_type = 'third_party_driver'
    SQL
  end
end
