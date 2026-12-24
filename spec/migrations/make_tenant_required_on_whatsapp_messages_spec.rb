require 'rails_helper'
require Rails.root.join('db/migrate/20261221180202_make_tenant_required_on_whatsapp_messages')

RSpec.describe MakeTenantRequiredOnWhatsappMessages do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:account) { create(:whatsapp_account) }
  let!(:device) { create(:whatsapp_device) }
  let!(:device_message) { create(:whatsapp_message) }
  let!(:shared_message) { create(:whatsapp_message) }
  let!(:sent_message) { create(:whatsapp_message, :sent) }

  before do
    migration.down
    Whatsapp::Message.update_all(tenant_id: nil, status_type: nil)
    Whatsapp::Message.where(id: [device_message.id, sent_message.id]).update_all("device_id = #{device.id}")
  end

  after { Whatsapp::Message.reset_column_information }

  def tenant_required?
    !Whatsapp::Message.connection.columns(:whatsapp_messages).find { |column| column.name == 'tenant_id' }.null
  end

  it 'fills the tenant of the messages left without one and requires it' do
    migration.up

    expect(device_message.reload.tenant_id).to eq(device.tenant_id)
    expect(shared_message.reload.tenant_id).to eq(account.tenant_id)
    expect(tenant_required?).to be(true)
  end

  it 'marks the messages sent without a status as sent' do
    migration.up

    expect(sent_message.reload.status_type).to eq('sent')
    expect(device_message.reload.status_type).to be_nil
  end

  context 'with a message that cannot be given a tenant' do
    let!(:other_account) { create(:whatsapp_account) }

    it 'aborts and keeps the tenant optional' do
      expect { migration.up }.to raise_error(described_class::MissingTenantError, /1 WhatsApp message/)

      expect(tenant_required?).to be(false)
      expect(shared_message.reload.tenant_id).to be_nil
    end

    context 'when the message is assigned to a tenant' do
      before { shared_message.update_columns(tenant_id: other_account.tenant_id) }

      it 'requires the tenant' do
        migration.up

        expect(tenant_required?).to be(true)
      end
    end
  end
end
