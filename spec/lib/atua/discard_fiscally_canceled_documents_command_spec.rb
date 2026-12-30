require 'rails_helper'

RSpec.describe Atua::DiscardFiscallyCanceledDocumentsCommand do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let!(:canceled) { create(:atua_transport_document, tenant:, fiscally_canceled_at: Time.zone.local(2026, 12, 21)) }
  let!(:valid) { create(:atua_transport_document, tenant:) }
  let!(:stranger) { create(:atua_transport_document, tenant: other_tenant, fiscally_canceled_at: Time.zone.local(2026, 12, 21)) }

  it 'removes only the documents of the tenant canceled in the SEFAZ, once' do
    expect(described_class.call(tenant)).to eq(1)

    expect(tenant.atua_transport_documents.active).to contain_exactly(valid)
    expect(canceled.reload).to be_fiscally_canceled
    expect(stranger.reload).to be_active
    expect(described_class.call(tenant)).to eq(0)
  end
end
