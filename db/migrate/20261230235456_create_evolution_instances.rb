class CreateEvolutionInstances < ActiveRecord::Migration[8.1]
  def up
    create_enum :evolution_instance_mode_type, %w[copilot team]
    create_instances
    copy_instances_of_accounts
  end

  def down
    drop_table :evolution_instances
    drop_enum :evolution_instance_mode_type
  end

  private

  def create_instances
    create_table :evolution_instances do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :instance_name, null: false
      t.enum :mode_type, enum_type: :evolution_instance_mode_type, null: false, default: 'team'
      t.datetime :default_at
      t.datetime :activated_at, default: -> { 'CURRENT_TIMESTAMP' }
      t.text :instance_token
      t.text :webhook_token
      t.enum :connection_status_type, enum_type: :evolution_account_connection_status_type
      t.datetime :connection_changed_at
      t.datetime :connection_lost_at
      t.datetime :connection_reported_at
      t.datetime :health_failed_at
      t.datetime :health_notified_at

      t.timestamps

      t.index %i[tenant_id instance_name], unique: true
      t.index :tenant_id, unique: true, where: 'default_at IS NOT NULL', name: 'index_evolution_instances_on_default_of_tenant'
    end
  end

  def copy_instances_of_accounts
    execute <<~SQL.squish
      INSERT INTO evolution_instances (
        tenant_id, name, instance_name, mode_type, default_at, activated_at, instance_token, webhook_token, connection_status_type,
        connection_changed_at, connection_lost_at, connection_reported_at, health_failed_at, health_notified_at, created_at, updated_at
      )
      SELECT
        tenant_id, 'Copiloto JR', COALESCE(NULLIF(instance_name, ''), 'copiloto-jr'), 'copilot', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP,
        instance_token, webhook_token, connection_status_type, connection_changed_at, connection_lost_at, connection_reported_at,
        health_failed_at, health_notified_at, created_at, CURRENT_TIMESTAMP
      FROM evolution_accounts
    SQL
  end
end
