class AddAdmissionAndDismissalToEmployees < ActiveRecord::Migration[8.0]
  def change
    change_table :employees, bulk: true do |t|
      t.integer :first_experience_days, null: false, default: 45
      t.date :dismissed_on
      t.date :severance_paid_on
    end
  end
end
