class AddAnticipationRateToFreightExpenses < ActiveRecord::Migration[8.1]
  def change
    add_reference :freight_expenses, :anticipation_rate, foreign_key: true
    add_column :freight_expenses, :anticipation_percentage, :decimal, precision: 8, scale: 5
  end
end
