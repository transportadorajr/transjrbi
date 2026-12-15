class AddFixedAtToWorkScheduleDays < ActiveRecord::Migration[8.1]
  def change
    add_column :work_schedule_days, :fixed_at, :datetime
  end
end
