class CreateRevenueProjectionMonthFactors < ActiveRecord::Migration[8.1]
  def change
    create_table :revenue_projection_month_factors do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.date :month, null: false
      t.decimal :value, precision: 6, scale: 4, null: false
      t.integer :observations_count, null: false, default: 0
      t.datetime :learned_at, null: false

      t.timestamps
    end

    add_index :revenue_projection_month_factors, %i[tenant_id month], unique: true
  end
end
