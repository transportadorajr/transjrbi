class AddStatusProviderAndTenantToWhatsappMessages < ActiveRecord::Migration[8.1]
  def change
    create_enum :whatsapp_message_provider_type, %w[river_whatsapp evolution]
    create_enum :whatsapp_message_status_type, %w[pending sent failed unknown]

    change_table :whatsapp_messages, bulk: true do |t|
      t.references :tenant, foreign_key: true
      t.enum :provider_type, enum_type: :whatsapp_message_provider_type, default: 'river_whatsapp'
      t.enum :status_type, enum_type: :whatsapp_message_status_type
      t.text :error_message
      t.string :delivery_id
      t.index :delivery_id, unique: true, where: 'delivery_id IS NOT NULL'
    end
  end
end
