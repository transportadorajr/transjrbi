require 'rails_helper'
require Rails.root.join('db/migrate/20261221172504_backfill_whatsapp_messages_tenant')
require Rails.root.join('db/migrate/20261221180202_make_tenant_required_on_whatsapp_messages')

RSpec.describe BackfillWhatsappMessagesTenant do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:account) { create(:whatsapp_account) }
  let!(:device) { create(:whatsapp_device) }
  let!(:device_message) { create(:whatsapp_message) }
  let!(:shared_message) { create(:whatsapp_message) }
  let!(:sent_message) { create(:whatsapp_message, :sent) }

  before do
    MakeTenantRequiredOnWhatsappMessages.new.tap { |instance| instance.verbose = false }.down
    Whatsapp::Message.update_all(tenant_id: nil, status_type: nil)
    Whatsapp::Message.where(id: [device_message.id, sent_message.id]).update_all("device_id = #{device.id}")
  end

  after { Whatsapp::Message.reset_column_information }

  it 'fills the tenant of a message by its device' do
    migration.up

    expect(device_message.reload.tenant_id).to eq(device.tenant_id)
  end

  it 'gives a message of the shared number to the tenant of the only account' do
    migration.up

    expect(shared_message.reload.tenant_id).to eq(account.tenant_id)
  end

  it 'marks the messages sent before the status as sent' do
    migration.up

    expect(sent_message.reload.status_type).to eq('sent')
    expect(device_message.reload.status_type).to be_nil
  end

  context 'with more than one account' do
    let!(:other_account) { create(:whatsapp_account) }

    it 'keeps a message of the shared number without a tenant' do
      migration.up

      expect(shared_message.reload.tenant_id).to be_nil
      expect(device_message.reload.tenant_id).to eq(device.tenant_id)
    end
  end
end
