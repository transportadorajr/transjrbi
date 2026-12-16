class CreateWhatsappAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :whatsapp_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :url
      t.text :api_token
      t.text :webhook_token
      t.text :admin_token

      t.timestamps
    end
  end
end
