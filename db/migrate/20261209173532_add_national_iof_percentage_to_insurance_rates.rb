class AddNationalIofPercentageToInsuranceRates < ActiveRecord::Migration[8.1]
  def change
    add_column :insurance_rates, :national_iof_percentage, :decimal, precision: 7, scale: 4, null: false, default: 0
  end
end
