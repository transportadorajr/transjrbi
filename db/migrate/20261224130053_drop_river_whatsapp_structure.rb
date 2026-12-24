class DropRiverWhatsappStructure < ActiveRecord::Migration[8.1]
  def change
    replace_message_index
    remove_reference :whatsapp_messages, :device, foreign_key: { to_table: :whatsapp_devices }
    remove_column :tenants, :whatsapp_provider_type, :enum, enum_type: :whatsapp_message_provider_type, null: false, default: 'river_whatsapp'
    drop_devices
    drop_accounts
  end

  private

  def replace_message_index
    add_index :whatsapp_messages, %i[tenant_id sender external_id], unique: true, nulls_not_distinct: true, where: 'external_id IS NOT NULL',
                                                                    name: 'index_whatsapp_messages_on_tenant_sender_and_external_id'
    remove_index :whatsapp_messages, %i[device_id sender external_id], unique: true, nulls_not_distinct: true, where: 'external_id IS NOT NULL',
                                                                       name: 'index_whatsapp_messages_on_device_sender_and_external_id'
  end

  def drop_devices
    drop_table :whatsapp_devices do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :external_id, index: { unique: true }
      t.text :api_token

      t.timestamps
    end
  end

  def drop_accounts
    drop_table :whatsapp_accounts do |t|
      t.references :tenant, null: false, foreign_key: true, index: { unique: true }
      t.string :url
      t.text :api_token
      t.text :webhook_token
      t.text :admin_token

      t.timestamps
    end
  end
end
