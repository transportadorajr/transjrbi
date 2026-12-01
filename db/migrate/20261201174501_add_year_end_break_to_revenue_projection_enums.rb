class AddYearEndBreakToRevenueProjectionEnums < ActiveRecord::Migration[8.1]
  def change
    add_enum_value :revenue_projection_day_type, 'year_end_break'
    add_enum_value :revenue_projection_factor_type, 'year_end_break'
  end
end
