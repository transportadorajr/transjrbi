require 'rails_helper'

RSpec.describe FreightSplit do
  let(:tenant) { create(:tenant) }

  it 'belongs to the transport document it splits without changing it' do
    document = create(:atua_transport_document, tenant:, freight_cents: 3_300_000)
    split = create(:freight_split, tenant:, transport_document: document)

    expect(document.reload.freight_split).to eq(split)
    expect(split).to have_attributes(fleet_amount: Money.from_cents(1_500_000), international_amount: Money.from_cents(1_800_000))
    expect(document.freight_cents).to eq(3_300_000)
  end

  it 'allows a single split per transport document' do
    document = create(:atua_transport_document, tenant:)
    create(:freight_split, tenant:, transport_document: document)

    expect { create(:freight_split, tenant:, transport_document: document) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
