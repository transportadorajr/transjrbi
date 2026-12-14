class AddDeviceAndDirectionToWhatsappMessages < ActiveRecord::Migration[8.1]
  def change
    create_enum :whatsapp_message_direction_type, %w[received sent]

    change_table :whatsapp_messages, bulk: true do |t|
      t.references :device, foreign_key: { to_table: :whatsapp_devices }
      t.enum :direction_type, enum_type: :whatsapp_message_direction_type, null: false, default: 'received'
      t.change_null :external_id, true
      t.change_null :sender, true
      t.index %i[device_id sender external_id], unique: true, nulls_not_distinct: true, where: 'external_id IS NOT NULL',
                                                name: 'index_whatsapp_messages_on_device_sender_and_external_id'
      t.remove_index column: %i[sender external_id], unique: true
    end
  end
end
