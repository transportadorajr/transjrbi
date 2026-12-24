class DeleteRiverWhatsappMessages < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      DELETE FROM whatsapp_messages WHERE provider_type = 'river_whatsapp' OR device_id IS NOT NULL
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
