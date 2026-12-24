require 'rails_helper'
require Rails.root.join('db/migrate/20261224130051_delete_river_whatsapp_messages')
require Rails.root.join('db/migrate/20261224130053_drop_river_whatsapp_structure')

RSpec.describe DeleteRiverWhatsappMessages do
  let(:connection) { ActiveRecord::Base.connection }
  let(:structure) { DropRiverWhatsappStructure.new.tap { |instance| instance.verbose = false } }
  let(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:user) { create(:user) }
  let!(:answered_message) { create(:whatsapp_message, tenant: user.tenant) }
  let!(:conversation) { create(:copilot_conversation, contact: create(:copilot_contact, tenant: user.tenant)) }
  let!(:copilot_message) { create(:copilot_message, whatsapp_message: answered_message, conversation:) }
  let!(:message_without_provider) { create(:whatsapp_message, tenant: user.tenant, provider_type: nil) }
  let!(:shared_message) { create(:whatsapp_message, tenant: user.tenant) }
  let!(:device_message) { create(:whatsapp_message, tenant: user.tenant) }

  before do
    structure.migrate(:down)
    device_id = connection.select_value(<<~SQL.squish)
      INSERT INTO whatsapp_devices (tenant_id, user_id, external_id, created_at, updated_at)
      VALUES (#{user.tenant_id}, #{user.id}, 'client-1', NOW(), NOW()) RETURNING id
    SQL
    connection.execute("UPDATE whatsapp_messages SET provider_type = 'river_whatsapp' WHERE id = #{shared_message.id}")
    connection.execute("UPDATE whatsapp_messages SET device_id = #{device_id} WHERE id = #{device_message.id}")
  end

  after { Whatsapp::Message.reset_column_information }

  it 'deletes only the messages of the removed gateway, so its tables can be dropped' do
    migration.migrate(:up)
    structure.migrate(:up)

    expect(Whatsapp::Message.all).to contain_exactly(answered_message, message_without_provider)
    expect(Copilot::Message.all).to contain_exactly(copilot_message)
    expect(connection.tables).not_to include('whatsapp_devices', 'whatsapp_accounts')
  end

  it 'cannot be undone' do
    expect { migration.migrate(:down) }.to raise_error(ActiveRecord::IrreversibleMigration)
  end
end
