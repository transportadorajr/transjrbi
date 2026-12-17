class CreateR2Accounts < ActiveRecord::Migration[8.1]
  def change
    create_table :r2_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :account_id
      t.string :bucket

      t.timestamps
    end
  end
end
