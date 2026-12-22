class CreateOpenAiAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :open_ai_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.text :api_key
      t.string :default_model, null: false, default: 'gpt-6-luna'

      t.timestamps
    end
  end
end
