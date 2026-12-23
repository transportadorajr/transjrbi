class CreateAtuaSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :atua_sessions do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :base_url, null: false
      t.string :username, null: false
      t.text :cookies, null: false

      t.timestamps
    end
  end
end
