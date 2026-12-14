class CreateWhatsappDevices < ActiveRecord::Migration[8.1]
  def change
    create_table :whatsapp_devices do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :external_id, index: { unique: true }
      t.text :api_token

      t.timestamps
    end
  end
end
