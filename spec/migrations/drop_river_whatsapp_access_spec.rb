require 'rails_helper'
require Rails.root.join('db/migrate/20261224132605_drop_river_whatsapp_access')
require Rails.root.join('db/migrate/20261231001338_remove_tenant_uniqueness_from_whatsapp_messages')

RSpec.describe DropRiverWhatsappAccess do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:devices) { Array.new(2) { create(:whatsapp_device, user: create(:user, tenant:)) } }
  let!(:messages) { create_list(:whatsapp_message, 3, tenant:) }

  before do
    RemoveTenantUniquenessFromWhatsappMessages.new.tap { |later_migration| later_migration.verbose = false }.migrate(:down)
    migration.migrate(:down)
    messages.zip([*devices, nil]).each do |message, device|
      connection.execute(<<~SQL.squish)
        UPDATE whatsapp_messages
        SET provider_type = 'river_whatsapp', device_id = #{device&.id || 'NULL'}, sender = 'same-sender', external_id = 'same-id'
        WHERE id = #{message.id}
      SQL
    end
  end

  after { [Whatsapp::Message, Whatsapp::Device, Tenant].each(&:reset_column_information) }

  it 'keeps every message with its device, even the same one received by more than one number' do
    migration.migrate(:up)

    expect(Whatsapp::Message.order(:id).map(&:device)).to eq([*devices, nil])
    expect(connection.tables).not_to include('whatsapp_accounts')
    expect(connection.columns(:whatsapp_devices).map(&:name)).not_to include('api_token', 'external_id')
  end
end
