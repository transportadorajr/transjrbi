class RemoveTenantUniquenessFromWhatsappMessages < ActiveRecord::Migration[8.1]
  INDEX_NAME = 'index_whatsapp_messages_on_tenant_sender_and_external_id'.freeze

  def up
    fill_messages_without_number

    remove_index :whatsapp_messages, name: INDEX_NAME
  end

  def down
    add_index :whatsapp_messages, %i[tenant_id sender external_id],
              unique: true, nulls_not_distinct: true, where: "external_id IS NOT NULL AND provider_type = 'evolution'", name: INDEX_NAME
  end

  private

  def fill_messages_without_number
    execute <<~SQL.squish
      UPDATE whatsapp_messages
      SET evolution_instance_id = evolution_instances.id,
          origin_type = CASE WHEN whatsapp_messages.direction_type = 'sent' THEN 'system'::whatsapp_message_origin_type END
      FROM evolution_instances
      WHERE evolution_instances.tenant_id = whatsapp_messages.tenant_id
        AND evolution_instances.default_at IS NOT NULL
        AND whatsapp_messages.evolution_instance_id IS NULL
        AND whatsapp_messages.provider_type = 'evolution'
    SQL
  end
end
