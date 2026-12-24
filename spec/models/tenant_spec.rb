require 'rails_helper'

RSpec.describe Tenant do
  describe 'integration accounts' do
    it 'removes the accounts of the integrations with the tenant' do
      tenant = create(:tenant)
      create(:atua_account, tenant:)
      create(:whatsapp_account, tenant:)
      create(:tomtom_account, tenant:)
      create(:open_ai_account, tenant:)

      expect { tenant.destroy! }
        .to change(Atua::Account, :count).by(-1)
        .and change(Whatsapp::Account, :count).by(-1)
        .and change(Tomtom::Account, :count).by(-1)
        .and change(OpenAi::Account, :count).by(-1)
    end
  end

  describe 'WhatsApp messages of a device' do
    let!(:tenant) { create(:tenant) }
    let!(:device) { create(:whatsapp_device, tenant:, user: create(:user)) }
    let!(:message) { create(:whatsapp_message, tenant:) }

    before { Whatsapp::Message.where(id: message.id).update_all("device_id = #{device.id}") }

    it 'are removed before the device they point to' do
      expect { tenant.destroy! }.to change(Whatsapp::Message, :count).by(-1).and change(Whatsapp::Device, :count).by(-1)
    end
  end

  describe 'Copiloto records' do
    let!(:tenant) { create(:tenant) }
    let!(:contact) { create(:copilot_contact, :driver, tenant:) }

    before do
      create(:copilot_message, conversation: create(:copilot_conversation, contact:))
      create(:copilot_faq, tenant:)
      create(:copilot_message)
    end

    it 'removes only the records of the removed tenant' do
      expect { tenant.destroy! }
        .to change(Copilot::Message, :count).from(2).to(1)
        .and change(Copilot::Conversation, :count).from(2).to(1)
        .and change(Copilot::Contact, :count).from(2).to(1)
        .and change(Copilot::Faq, :count).from(1).to(0)
    end
  end

  describe '.by_name' do
    let!(:transjr) { create(:tenant, name: 'Transportadora JR Ltda', trade_name: 'TransJR') }
    let!(:rodominas) { create(:tenant, name: 'Rodoviário Minas S.A.', trade_name: 'RodoMinas') }

    it 'finds the tenants by the legal name' do
      expect(described_class.by_name('transportadora')).to eq([transjr])
    end

    it 'finds the tenants by the trade name' do
      expect(described_class.by_name('rodomin')).to eq([rodominas])
    end
  end

  describe '#owner' do
    let!(:tenant) { create(:tenant) }
    let!(:operator) { create(:user, tenant:, user_type: :operator) }
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    it 'returns the user with the owner profile' do
      expect(tenant.owner).to eq(owner)
    end
  end

  describe '#billable_freights' do
    let(:tenant) { create(:tenant) }
    let!(:freight) { create(:atua_transport_document, tenant:) }
    let!(:without_issuer) { create(:atua_transport_document, tenant:, issuer_code: nil) }

    before do
      create(:excluded_issuer, tenant:, code: 77, name: 'ROBO')
      create(:atua_transport_document, tenant:, issuer_code: 77)
      create(:atua_transport_document, tenant:, vehicle_sale: true)
      create(:atua_transport_document)
    end

    it 'lists the freights of the tenant out of the excluded issuers' do
      expect(tenant.billable_freights).to contain_exactly(freight, without_issuer)
    end

    it 'counts again the freights of an excluded issuer that was deactivated' do
      tenant.excluded_issuers.update_all(activated_at: nil)

      expect(tenant.billable_freights.pluck(:issuer_code)).to include(77)
      expect(tenant.billable_freights.count).to eq(3)
    end
  end

  describe '#last_synced_at' do
    let(:tenant) { create(:tenant) }

    it 'returns the end of the last succeeded import' do
      create(:atua_import, tenant:, status_type: 'succeeded', finished_at: Time.zone.local(2026, 11, 11, 14))
      create(:atua_import, tenant:, status_type: 'failed', finished_at: Time.zone.local(2026, 11, 11, 15))
      create(:atua_import, status_type: 'succeeded', finished_at: Time.zone.local(2026, 11, 11, 16))

      expect(tenant.last_synced_at).to eq(Time.zone.local(2026, 11, 11, 14))
    end

    it 'is nil before the first import' do
      expect(tenant.last_synced_at).to be_nil
    end
  end

  describe '#last_synced_at_of' do
    let!(:tenant) { create(:tenant) }

    before do
      create(:atua_import, tenant:, report_type: 'manifests', status_type: 'succeeded', finished_at: Time.zone.local(2026, 11, 10, 9))
      create(:atua_import, tenant:, report_type: 'manifests', status_type: 'succeeded', finished_at: Time.zone.local(2026, 11, 11, 9))
      create(:atua_import, tenant:, report_type: 'transport_documents', status_type: 'succeeded', finished_at: Time.zone.local(2026, 11, 11, 14))
    end

    it 'returns the oldest among the last imports of the reports' do
      expect(tenant.last_synced_at_of(%i[transport_documents manifests])).to eq(Time.zone.local(2026, 11, 11, 9))
    end

    it 'is nil when one of the reports was never imported' do
      expect(tenant.last_synced_at_of(%i[manifests expenses])).to be_nil
    end
  end
end
