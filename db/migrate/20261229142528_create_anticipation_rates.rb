class CreateAnticipationRates < ActiveRecord::Migration[8.1]
  def change
    create_table :anticipation_rates do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.references :customer_group, null: false, foreign_key: true
      t.date :valid_from, null: false
      t.decimal :percentage, precision: 8, scale: 5, null: false

      t.timestamps
    end

    add_index :anticipation_rates, %i[tenant_id customer_group_id valid_from], unique: true, name: 'index_anticipation_rates_on_validity'
  end
end
