require 'rails_helper'

RSpec.describe Atua::DiscardDisagreedDocumentsCommand do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }

  context 'with a disagreed document, its replacement and a disagreed document of another tenant' do
    let!(:disagreed) { create(:atua_transport_document, tenant:, number: '76185', disagreed_at: Time.zone.local(2026, 12, 8)) }
    let!(:replacement) { create(:atua_transport_document, tenant:, number: '76237') }
    let!(:other_tenant_disagreed) { create(:atua_transport_document, tenant: other_tenant, number: '76185', disagreed_at: Time.zone.local(2026, 12, 8)) }
    let!(:manifest_link) { create(:atua_transport_document_manifest, tenant:, transport_document_code: disagreed.code, manifest_number: '42001') }
    let!(:freight_expense) { create(:freight_expense, tenant:, transport_document: disagreed) }

    it 'removes only the disagreed document of the tenant, with its manifest links and freight expenses' do
      expect(described_class.call(tenant)).to eq(1)

      expect(tenant.atua_transport_documents.active).to contain_exactly(replacement)
      expect(disagreed.reload).to be_disagreed
      expect(manifest_link.reload.removed_from_atua_at).to be_present
      expect(FreightExpense.exists?(freight_expense.id)).to be(false)
      expect(other_tenant_disagreed.reload.removed_from_atua_at).to be_nil
    end

    it 'finds nothing left on a second run' do
      described_class.call(tenant)

      expect(described_class.call(tenant)).to eq(0)
    end
  end
end
