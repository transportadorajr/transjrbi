class MakeTenantRequiredOnWhatsappMessages < ActiveRecord::Migration[8.1]
  class MissingTenantError < StandardError; end

  def up
    backfill_tenants
    backfill_statuses
    ensure_every_message_has_a_tenant

    change_column_null :whatsapp_messages, :tenant_id, false
  end

  def down
    change_column_null :whatsapp_messages, :tenant_id, true
  end

  private

  def backfill_tenants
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
  end

  def backfill_statuses
    execute <<~SQL.squish
      UPDATE whatsapp_messages SET status_type = 'sent' WHERE direction_type = 'sent' AND status_type IS NULL
    SQL
  end

  def ensure_every_message_has_a_tenant
    missing = select_value('SELECT COUNT(*) FROM whatsapp_messages WHERE tenant_id IS NULL').to_i
    return if missing.zero?

    raise MissingTenantError, "#{missing} WhatsApp message(s) still have no tenant; assign them before requiring the column"
  end
end
