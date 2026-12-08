class CreateFreightSplitRules < ActiveRecord::Migration[8.1]
  def change
    create_table :freight_split_rules do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :customer_group, null: false, foreign_key: true
      t.string :name, null: false
      t.string :origin_city, null: false
      t.string :origin_state, null: false
      t.string :recipient_terms, array: true, default: [], null: false
      t.bigint :rate_cents, null: false
      t.date :valid_month, null: false
      t.string :international_plate, null: false
      t.bigint :international_driver_code
      t.string :international_driver_name, null: false
      t.datetime :activated_at, default: -> { 'CURRENT_TIMESTAMP' }

      t.timestamps
    end
  end
end
