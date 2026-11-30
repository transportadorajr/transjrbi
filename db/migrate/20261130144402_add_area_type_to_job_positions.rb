class AddAreaTypeToJobPositions < ActiveRecord::Migration[8.1]
  AREA_TYPES_BY_NAME = {
    'driver' => ['MOTORISTA DE CARRETA', 'MOTORISTA DE RODOTREM', 'MANOBRISTA'],
    'mechanic' => ['MECÂNICO', 'AUXILIAR DE MECÂNICO', 'ENCARREGADO DE OFICINA'],
  }.freeze

  def up
    create_enum :job_position_area_type, %w[driver mechanic administrative]
    add_column :job_positions, :area_type, :enum, enum_type: :job_position_area_type, null: false, default: 'administrative'
    add_index :job_positions, %i[tenant_id area_type]

    AREA_TYPES_BY_NAME.each do |area_type, names|
      execute sanitize(['UPDATE job_positions SET area_type = ? WHERE name IN (?)', area_type, names])
    end
  end

  def down
    remove_column :job_positions, :area_type
    drop_enum :job_position_area_type
  end

  private

  def sanitize(sql)
    ActiveRecord::Base.sanitize_sql_array(sql)
  end
end
