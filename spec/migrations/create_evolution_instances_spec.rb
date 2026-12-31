require 'rails_helper'
require Rails.root.join('db/migrate/20261230235456_create_evolution_instances')
require Rails.root.join('db/migrate/20261230235457_add_evolution_instance_to_whatsapp_messages')

RSpec.describe CreateEvolutionInstances do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migrations) { [described_class, AddEvolutionInstanceToWhatsappMessages].map { |migration| migration.new.tap { |instance| instance.verbose = false } } }

  let!(:tenant) { create(:tenant) }
  let!(:instance) { create(:evolution_instance, tenant:) }
  let!(:unnamed_account) { create(:evolution_account) }
  let!(:received_message) { create(:whatsapp_message, tenant:) }
  let!(:sent_message) { create(:whatsapp_message, :sent, tenant:) }
  let!(:old_message) { create(:whatsapp_message, tenant:) }

  before do
    connection.execute(<<~SQL.squish)
      UPDATE evolution_accounts
      SET instance_name = 'homologacao', instance_token = instances.instance_token, webhook_token = instances.webhook_token,
          connection_status_type = 'open', connection_changed_at = '2026-12-20 08:00'
      FROM evolution_instances instances
      WHERE instances.tenant_id = evolution_accounts.tenant_id
    SQL
    Whatsapp::Message.where(id: old_message.id).update_all("provider_type = 'river_whatsapp'")
    migrations.reverse_each { |migration| migration.migrate(:down) }
    migrations.each { |migration| migration.migrate(:up) }
    [Evolution::Instance, Whatsapp::Message].each(&:reset_column_information)
  end

  after { [Evolution::Instance, Whatsapp::Message].each(&:reset_column_information) }

  it 'keeps the connected number of each account as the default one, with the same access' do
    expect(Evolution::Instance.count).to eq(2)
    expect(Evolution::Instance.default_for(tenant)).to have_attributes(
      name: 'Copiloto JR', instance_name: 'homologacao', mode_type: 'copilot', instance_token: 'instance-token', webhook_token: 'webhook-token',
      connection_status_type: 'open', connection_changed_at: be_present, activated?: true
    )
    expect(Evolution::Instance.default_for(unnamed_account.tenant)).to have_attributes(instance_name: 'copiloto-jr', instance_token: nil)
  end

  it 'links the messages of the Evolution API to the number and leaves the history of the removed gateway alone' do
    default_instance = Evolution::Instance.default_for(tenant)

    expect(received_message.reload).to have_attributes(evolution_instance: default_instance, origin_type: nil)
    expect(sent_message.reload).to have_attributes(evolution_instance: default_instance, origin_type: 'system')
    expect(old_message.reload).to have_attributes(evolution_instance: nil, origin_type: nil)
  end
end
