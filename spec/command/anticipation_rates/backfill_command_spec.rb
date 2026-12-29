require 'rails_helper'

RSpec.describe AnticipationRates::BackfillCommand do
  let(:tenant) { create(:tenant) }

  context 'with the Usiminas group' do
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
    let!(:document) do
      create(:atua_customer, tenant:, code: 501, customer_group: usiminas)
      create(:atua_transport_document, tenant:, taker_code: 501, freight_cents: 1_000_000, issued_at: Time.zone.local(2026, 9, 3, 8))
    end

    it 'creates the rate in force since the first transport document and discounts it' do
      expect { described_class.call(tenant) }.to change(AnticipationRate, :count).by(1)

      expect(AnticipationRate.last).to have_attributes(tenant:, customer_group: usiminas, valid_from: Date.new(2026, 9, 3), percentage: BigDecimal('1.23608'))
      expect(FreightExpense.anticipation.find_by!(transport_document: document).amount_cents).to eq(12_361)
    end

    it 'can run again without duplicating or changing the rate' do
      rate = described_class.call(tenant)
      rate.update!(percentage: BigDecimal('1.5'))

      expect { expect(described_class.call(tenant)).to eq(rate) }.not_to change(AnticipationRate, :count)
      expect(rate.reload.percentage).to eq(BigDecimal('1.5'))
    end
  end

  it 'creates nothing for a tenant without the Usiminas group' do
    create(:customer_group, tenant:, name: 'GERDAU')

    expect { expect(described_class.call(tenant)).to be_nil }.not_to change(AnticipationRate, :count)
  end
end
