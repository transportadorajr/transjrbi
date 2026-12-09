require 'rails_helper'

RSpec.describe Dashboard::FreightSplitSummary do
  subject(:dashboard) { described_class.new(tenant.atua_transport_documents.export_split_documents) }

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

    it 'lists the split CT-es of the relation with their shares' do
      expect(dashboard.document_rows.map { |row| [row.id, row[:export_fleet_cents], row[:export_international_cents], row[:export_weight_tons]] })
        .to contain_exactly([november.transport_document_id, 1_250_000, 1_250_000, BigDecimal('25')],
                            [late_october.transport_document_id, 1_425_000, 1_575_000, BigDecimal('28.5')],
                            [early_october.transport_document_id, 1_500_000, 1_800_000, BigDecimal('30')])
    end

    it 'only sums the splits of the given relation' do
      summary = described_class.new(tenant.atua_transport_documents.export_split_documents.by_issued_start(Date.new(2026, 11, 1)))

      expect(summary.totals).to have_attributes(documents_count: 1, fleet: Money.from_cents(1_250_000))
      expect(summary.month_rows.map(&:month)).to eq([Date.new(2026, 11, 1)])
    end
  end

  context 'with export CEs of Arcelor' do
    let(:arcelor_ce) do
      { document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL S.A.', origin_city: 'FOZ DO IGUACU', origin_state: 'PR' }
    end
    let!(:split_document) do
      create(:atua_transport_document, tenant:, freight_cents: 3_300_000, issued_at: Time.zone.local(2026, 11, 5, 9))
    end
    let!(:by_tons) do
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 2_000_000, weight_tons: BigDecimal('32.5'),
                                       issued_at: Time.zone.local(2026, 11, 10, 9))
    end
    let!(:by_kg) do
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 1_000_000, weight_tons: nil, weight_kg: BigDecimal('27450'),
                                       issued_at: Time.zone.local(2026, 11, 12, 9))
    end

    before do
      create(:freight_split, tenant:, transport_document: split_document, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000,
                             international_amount_cents: 1_800_000)
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 900_000, canceled_at: Time.zone.local(2026, 11, 11, 9),
                                       issued_at: Time.zone.local(2026, 11, 11, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 800_000, removed_from_atua_at: Time.current,
                                       issued_at: Time.zone.local(2026, 11, 11, 9))
      create(:atua_transport_document, tenant:, taker_name: 'ARCELORMITTAL BRASIL S.A.', freight_cents: 700_000,
                                       issued_at: Time.zone.local(2026, 11, 11, 9))
      create(:atua_transport_document, tenant: other_tenant, **arcelor_ce, freight_cents: 600_000, issued_at: Time.zone.local(2026, 11, 11, 9))
    end

    it 'adds the whole freight of the active CEs of Arcelor to the export share, with their own weight' do
      expect(dashboard.totals).to have_attributes(documents_count: 3, weight_tons: BigDecimal('89.95'), fleet: Money.from_cents(1_500_000),
                                                  international: Money.from_cents(4_800_000), freight: Money.from_cents(6_300_000))
    end

    it 'lists the CEs of Arcelor with no fleet share' do
      expect(dashboard.document_rows.map { |row| [row.id, row[:export_fleet_cents], row[:export_international_cents], row[:export_weight_tons]] })
        .to contain_exactly([split_document.id, 1_500_000, 1_800_000, BigDecimal('30')], [by_tons.id, 0, 2_000_000, BigDecimal('32.5')],
                            [by_kg.id, 0, 1_000_000, BigDecimal('27.45')])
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
