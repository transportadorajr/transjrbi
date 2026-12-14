class CreateWhatsappMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :whatsapp_messages do |t|
      t.string :external_id, null: false
      t.string :sender, null: false
      t.string :phone
      t.string :sender_name
      t.string :content_type, null: false
      t.text :body
      t.datetime :sent_at, null: false

      t.timestamps
    end

    add_index :whatsapp_messages, %i[sender external_id], unique: true
    add_index :whatsapp_messages, :phone
    add_index :whatsapp_messages, :sent_at
  end
end
