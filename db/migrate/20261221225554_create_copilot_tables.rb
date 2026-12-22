class CreateCopilotTables < ActiveRecord::Migration[8.1]
  def change
    create_enum :copilot_contact_profile_type, %w[driver administrative]

    create_contacts
    create_conversations
    create_messages
    create_faqs
  end

  private

  def create_contacts
    create_table :copilot_contacts do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.references :employee, foreign_key: true
      t.references :driver, foreign_key: true
      t.string :name, null: false
      t.string :phone, null: false
      t.enum :profile_type, enum_type: :copilot_contact_profile_type, null: false
      t.string :default_plate
      t.datetime :activated_at, default: -> { 'CURRENT_TIMESTAMP' }

      t.timestamps

      t.index %i[tenant_id phone], unique: true
    end
  end

  def create_conversations
    create_table :copilot_conversations do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.references :contact, null: false, foreign_key: { to_table: :copilot_contacts }, index: false
      t.datetime :started_at, null: false
      t.datetime :last_activity_at, null: false
      t.text :summary

      t.timestamps

      t.index %i[tenant_id last_activity_at]
      t.index %i[contact_id last_activity_at]
    end
  end

  def create_messages
    create_table :copilot_messages do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: { to_table: :copilot_conversations }
      t.references :whatsapp_message, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.integer :input_tokens
      t.integer :output_tokens
      t.jsonb :tools_used, null: false, default: []
      t.text :error_message

      t.timestamps
    end
  end

  def create_faqs
    create_table :copilot_faqs do |t|
      t.references :tenant, null: false, foreign_key: true
      t.text :question, null: false
      t.text :answer, null: false
      t.string :category
      t.datetime :activated_at, default: -> { 'CURRENT_TIMESTAMP' }

      t.timestamps
    end
  end
end
