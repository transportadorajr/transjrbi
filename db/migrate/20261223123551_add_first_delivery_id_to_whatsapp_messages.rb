class AddFirstDeliveryIdToWhatsappMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :whatsapp_messages, :first_delivery_id, :string
    add_index :whatsapp_messages, :first_delivery_id
  end
end
