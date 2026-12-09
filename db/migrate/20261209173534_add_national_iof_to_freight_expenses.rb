class AddNationalIofToFreightExpenses < ActiveRecord::Migration[8.1]
  def change
    add_column :freight_expenses, :national_iof_percentage, :decimal, precision: 7, scale: 4
    add_column :freight_expenses, :national_iof_cents, :bigint, null: false, default: 0
  end
end
