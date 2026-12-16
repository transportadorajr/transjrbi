class CreateTomtomAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :tomtom_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.text :api_key

      t.timestamps
    end
  end
end
