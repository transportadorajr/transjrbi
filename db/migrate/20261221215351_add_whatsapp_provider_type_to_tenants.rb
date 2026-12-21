class AddWhatsappProviderTypeToTenants < ActiveRecord::Migration[8.1]
  def change
    add_column :tenants, :whatsapp_provider_type, :enum, enum_type: :whatsapp_message_provider_type, null: false, default: 'river_whatsapp'
  end
end
