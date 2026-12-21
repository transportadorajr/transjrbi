class CreateEvolutionAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :evolution_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :url
      t.text :api_key
      t.string :instance_name
      t.text :instance_token
      t.text :webhook_token

      t.timestamps
    end
  end
end
