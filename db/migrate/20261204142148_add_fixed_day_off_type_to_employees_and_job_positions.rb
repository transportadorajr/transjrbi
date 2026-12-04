class AddFixedDayOffTypeToEmployeesAndJobPositions < ActiveRecord::Migration[8.1]
  def change
    create_enum :weekday_type, %w[monday tuesday wednesday thursday friday saturday]

    add_column :employees, :fixed_day_off_type, :enum, enum_type: :weekday_type
    add_column :job_positions, :fixed_day_off_type, :enum, enum_type: :weekday_type
  end
end
