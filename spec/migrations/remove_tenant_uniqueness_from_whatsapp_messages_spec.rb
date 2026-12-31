require 'rails_helper'
require Rails.root.join('db/migrate/20261231001338_remove_tenant_uniqueness_from_whatsapp_messages')

RSpec.describe RemoveTenantUniquenessFromWhatsappMessages do
  let(:migration) { described_class.new.tap { |record| record.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:instance) { create(:evolution_instance, tenant:) }
  let!(:team_instance) { create(:evolution_instance, :team, tenant:) }
  let!(:received_message) { create(:whatsapp_message, tenant:) }
  let!(:sent_message) { create(:whatsapp_message, :sent, tenant:) }
  let!(:team_message) { create(:whatsapp_message, tenant:, evolution_instance: team_instance) }
  let!(:old_message) { create(:whatsapp_message, tenant:) }

  before do
    Whatsapp::Message.where(id: old_message.id).update_all("provider_type = 'river_whatsapp'")
    migration.migrate(:down)
    migration.migrate(:up)
  end

  it 'links to the default number only the messages of the Evolution API stored without one' do
    expect(received_message.reload).to have_attributes(evolution_instance: instance, origin_type: nil)
    expect(sent_message.reload).to have_attributes(evolution_instance: instance, origin_type: 'system')
    expect(team_message.reload).to have_attributes(evolution_instance: team_instance)
    expect(old_message.reload).to have_attributes(evolution_instance: nil, origin_type: nil)
  end

  it 'removes the uniqueness that ignores the number' do
    names = ActiveRecord::Base.connection.indexes(:whatsapp_messages).map(&:name)

    expect(names).to include('index_whatsapp_messages_on_instance_sender_and_external_id')
    expect(names).not_to include(described_class::INDEX_NAME)
  end
end
