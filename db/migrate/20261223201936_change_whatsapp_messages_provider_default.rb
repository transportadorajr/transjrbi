class ChangeWhatsappMessagesProviderDefault < ActiveRecord::Migration[8.1]
  def change
    change_column_default :whatsapp_messages, :provider_type, from: 'river_whatsapp', to: 'evolution'
  end
end
