require 'rails_helper'

RSpec.describe Dashboard::ExportBilling do
  subject(:dashboard) { described_class.new(tenant.atua_transport_documents.export_billings) }

  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }

  context 'with billing CEs and split CT-es in two months' do
    let!(:october_ce) do
      create(:atua_transport_document, tenant:, document_kind: 'ce', plate: 'INT6R00', freight_cents: 2_000_000,
                                       issued_at: Time.zone.local(2026, 10, 5, 9))
    end
    let!(:late_october_cte) do
      create(:atua_transport_document, tenant:, freight_cents: 3_300_000, issued_at: Time.zone.local(2026, 10, 31, 23, 30))
    end
    let!(:november_cte) do
      create(:atua_transport_document, tenant:, freight_cents: 2_500_000, issued_at: Time.zone.local(2026, 11, 3, 8))
    end

    before do
      create(:freight_split, tenant:, transport_document: late_october_cte, fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
      create(:freight_split, tenant:, transport_document: november_cte, fleet_amount_cents: 1_250_000, international_amount_cents: 1_250_000)
      create(:atua_transport_document, tenant:, freight_cents: 9_900_000, issued_at: Time.zone.local(2026, 10, 10, 9))
      create(:atua_transport_document, tenant: other_tenant, document_kind: 'ce', plate: 'INT6R00', freight_cents: 7_700_000)
    end

    it 'sums the billing CEs and the export share of the split CT-es by month of issue, from the most recent month' do
      expect(dashboard.month_rows.map(&:to_h)).to eq(
        [
          { month: Date.new(2026, 11, 1), documents_count: 1, billing_cents: 0, split_cents: 1_250_000 },
          { month: Date.new(2026, 10, 1), documents_count: 2, billing_cents: 2_000_000, split_cents: 1_800_000 },
        ],
      )
    end

    it 'sums every document of the relation' do
      expect(dashboard.totals).to have_attributes(month: nil, documents_count: 3, billing: Money.from_cents(2_000_000),
                                                  split: Money.from_cents(3_050_000), total: Money.from_cents(5_050_000))
    end

    it 'lists the documents of the relation' do
      expect(dashboard.listed_documents).to contain_exactly(october_ce, late_october_cte, november_cte)
    end

    it 'only sums the documents of the given relation' do
      billing = described_class.new(tenant.atua_transport_documents.export_billings.by_issued_start('2026-11-01'))

      expect(billing.totals).to have_attributes(documents_count: 1, total: Money.from_cents(1_250_000))
      expect(billing.month_rows.map(&:month)).to eq([Date.new(2026, 11, 1)])
    end
  end

  context 'without export billing documents' do
    it 'has no month and zeroed totals' do
      expect(dashboard.month_rows).to eq([])
      expect(dashboard.totals).to have_attributes(documents_count: 0, billing: Money.from_cents(0), split: Money.from_cents(0),
                                                  total: Money.from_cents(0))
    end
  end
end
