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
      rate = described_class.call(tenant).sole
      rate.update!(percentage: BigDecimal('1.5'))

      expect { expect(described_class.call(tenant)).to be_empty }.not_to change(AnticipationRate, :count)
      expect(rate.reload.percentage).to eq(BigDecimal('1.5'))
    end
  end

  context 'with the Usiminas rate already registered and the Gerdau group' do
    let!(:usiminas_rate) { create(:anticipation_rate, tenant:, customer_group: create(:customer_group, tenant:, name: 'USIMINAS')) }
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
    let!(:document) do
      create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
      create(:atua_transport_document, tenant:, taker_code: 6678, freight_cents: 1_000_000, issued_at: Time.zone.local(2025, 12, 2, 8))
    end

    it 'creates only the Gerdau rate of 1.30% and discounts it' do
      expect { described_class.call(tenant) }.to change(AnticipationRate, :count).by(1)

      expect(gerdau.anticipation_rates.sole).to have_attributes(tenant:, valid_from: Date.new(2025, 12, 2), percentage: BigDecimal('1.3'))
      expect(usiminas_rate.reload.percentage).to eq(BigDecimal('1.23608'))
      expect(document.freight_expenses.anticipation.sole.amount_cents).to eq(13_000)
    end
  end

  it 'creates nothing for a tenant without the anticipated groups' do
    create(:customer_group, tenant:, name: 'ALAMEDA')

    expect { expect(described_class.call(tenant)).to be_empty }.not_to change(AnticipationRate, :count)
  end
end
