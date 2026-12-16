class CreateAtuaAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :atua_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :url
      t.string :username
      t.text :password
      t.text :device_cookie
      t.text :device_hash

      t.timestamps
    end
  end
end
