require 'rails_helper'

RSpec.describe Dashboard::FreightSplitSummary do
  subject(:dashboard) { described_class.new(tenant.freight_splits) }

  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }

  context 'with split CT-es in two months' do
    let!(:early_october) do
      create(:freight_split, tenant:, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000,
                             transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 10, 5, 9)))
    end
    let!(:late_october) do
      create(:freight_split, tenant:, weight_tons: BigDecimal('28.5'), fleet_amount_cents: 1_425_000, international_amount_cents: 1_575_000,
                             transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 10, 31, 23, 30)))
    end
    let!(:november) do
      create(:freight_split, tenant:, weight_tons: BigDecimal('25'), fleet_amount_cents: 1_250_000, international_amount_cents: 1_250_000,
                             transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 11, 3, 8)))
    end
    let!(:stranger) do
      create(:freight_split, tenant: other_tenant, transport_document: create(:atua_transport_document, tenant: other_tenant))
    end

    it 'sums the splits by month of issue, from the most recent month, in the local time zone' do
      expect(dashboard.month_rows.map(&:to_h)).to eq(
        [
          { month: Date.new(2026, 11, 1), documents_count: 1, weight_tons: BigDecimal('25'), fleet_cents: 1_250_000,
            international_cents: 1_250_000 },
          { month: Date.new(2026, 10, 1), documents_count: 2, weight_tons: BigDecimal('58.5'), fleet_cents: 2_925_000,
            international_cents: 3_375_000 },
        ],
      )
    end

    it 'sums every split of the tenant with the freight of the CT-es' do
      expect(dashboard.totals).to have_attributes(month: nil, documents_count: 3, weight_tons: BigDecimal('83.5'),
                                                  fleet: Money.from_cents(4_175_000), international: Money.from_cents(4_625_000),
                                                  freight: Money.from_cents(8_800_000))
    end

    it 'lists the split CT-es from the most recently issued' do
      expect(dashboard.documents).to eq([november, late_october, early_october])
    end

    it 'only sums the splits of the given relation' do
      summary = described_class.new(tenant.freight_splits.by_period_start(Date.new(2026, 11, 1)))

      expect(summary.totals).to have_attributes(documents_count: 1, fleet: Money.from_cents(1_250_000))
      expect(summary.month_rows.map(&:month)).to eq([Date.new(2026, 11, 1)])
    end
  end

  context 'without split CT-es' do
    it 'has no month and zeroed totals' do
      expect(dashboard.month_rows).to eq([])
      expect(dashboard.totals).to have_attributes(documents_count: 0, weight_tons: 0, fleet: Money.from_cents(0),
                                                  international: Money.from_cents(0), freight: Money.from_cents(0))
    end
  end
end
