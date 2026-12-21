class BackfillWhatsappMessagesTenant < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE whatsapp_messages
      SET tenant_id = whatsapp_devices.tenant_id
      FROM whatsapp_devices
      WHERE whatsapp_devices.id = whatsapp_messages.device_id AND whatsapp_messages.tenant_id IS NULL
    SQL

    execute <<~SQL.squish
      UPDATE whatsapp_messages
      SET tenant_id = (SELECT tenant_id FROM whatsapp_accounts)
      WHERE device_id IS NULL AND tenant_id IS NULL AND (SELECT COUNT(*) FROM whatsapp_accounts) = 1
    SQL

    execute <<~SQL.squish
      UPDATE whatsapp_messages SET status_type = 'sent' WHERE direction_type = 'sent' AND status_type IS NULL
    SQL
  end

  def down; end
end
