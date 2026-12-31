class AddEvolutionInstanceToWhatsappMessages < ActiveRecord::Migration[8.1]
  def up
    create_enum :whatsapp_message_origin_type, %w[system device]

    change_table :whatsapp_messages, bulk: true do |t|
      t.references :evolution_instance, foreign_key: true
      t.enum :origin_type, enum_type: :whatsapp_message_origin_type
    end

    fill_stored_messages

    add_index :whatsapp_messages, %i[tenant_id evolution_instance_id sender external_id],
              unique: true, nulls_not_distinct: true, where: "external_id IS NOT NULL AND provider_type = 'evolution'",
              name: 'index_whatsapp_messages_on_instance_sender_and_external_id'
  end

  def down
    remove_index :whatsapp_messages, name: 'index_whatsapp_messages_on_instance_sender_and_external_id'

    change_table :whatsapp_messages, bulk: true do |t|
      t.remove :origin_type
      t.remove_references :evolution_instance, foreign_key: true
    end

    drop_enum :whatsapp_message_origin_type
  end

  private

  def fill_stored_messages
    execute <<~SQL.squish
      UPDATE whatsapp_messages
      SET evolution_instance_id = evolution_instances.id,
          origin_type = CASE WHEN whatsapp_messages.direction_type = 'sent' THEN 'system'::whatsapp_message_origin_type END
      FROM evolution_instances
      WHERE evolution_instances.tenant_id = whatsapp_messages.tenant_id
        AND evolution_instances.default_at IS NOT NULL
        AND whatsapp_messages.provider_type = 'evolution'
    SQL
  end
end
