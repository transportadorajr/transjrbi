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

    it 'sums every split of the tenant with the freight of the CT-es' do
      expect(dashboard.totals).to have_attributes(documents_count: 3, weight_tons: BigDecimal('83.5'),
                                                  fleet: Money.from_cents(4_175_000), international: Money.from_cents(4_625_000),
                                                  freight: Money.from_cents(8_800_000))
    end

    it 'lists the split CT-es of the relation with their shares' do
      expect(dashboard.document_rows.map { |row| [row.id, row[:export_fleet_cents], row[:export_international_cents], row[:export_weight_tons]] })
        .to contain_exactly([november.transport_document_id, 1_250_000, 1_250_000, BigDecimal('25')],
                            [late_october.transport_document_id, 1_425_000, 1_575_000, BigDecimal('28.5')],
                            [early_october.transport_document_id, 1_500_000, 1_800_000, BigDecimal('30')])
    end

    it 'only sums the documents of the given month, in the local time zone' do
      summary = described_class.new(tenant.atua_transport_documents.export_split_documents.by_period(Date.new(2026, 10, 1), Date.new(2026, 10, 31)))

      expect(summary.totals).to have_attributes(documents_count: 2, weight_tons: BigDecimal('58.5'), fleet: Money.from_cents(2_925_000),
                                                international: Money.from_cents(3_375_000))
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

  context 'with export CT-es of Arcelor' do
    let(:arcelor_cte) do
      { cargo_destination_type: 'export', taker_name: 'ARCELORMITTAL BRASIL S A', destination_city: 'FOZ DO IGUACU', destination_state: 'PR' }
    end
    let!(:national_leg) do
      create(:atua_transport_document, tenant:, **arcelor_cte, freight_cents: 2_500_000, weight_tons: BigDecimal('32.5'),
                                       issued_at: Time.zone.local(2026, 11, 10, 9))
    end
    let!(:international_leg) do
      create(:atua_transport_document, tenant:, document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL S.A.',
                                       freight_cents: 2_000_000, weight_tons: BigDecimal('32.5'), issued_at: Time.zone.local(2026, 11, 11, 9))
    end

    before do
      create(:atua_transport_document, tenant:, **arcelor_cte, freight_cents: 900_000, canceled_at: Time.zone.local(2026, 11, 12, 9),
                                       issued_at: Time.zone.local(2026, 11, 12, 9))
      create(:atua_transport_document, tenant:, **arcelor_cte, cargo_destination_type: 'national', freight_cents: 800_000,
                                       issued_at: Time.zone.local(2026, 11, 12, 9))
      create(:atua_transport_document, tenant:, **arcelor_cte, taker_name: 'OUTRO CLIENTE LTDA', freight_cents: 700_000,
                                       issued_at: Time.zone.local(2026, 11, 12, 9))
      create(:atua_transport_document, tenant: other_tenant, **arcelor_cte, freight_cents: 600_000, issued_at: Time.zone.local(2026, 11, 12, 9))
    end

    it 'adds the whole freight of the national leg CT-es of Arcelor to the fleet share, counting the weight only on the CE' do
      expect(dashboard.totals).to have_attributes(documents_count: 2, weight_tons: BigDecimal('32.5'), fleet: Money.from_cents(2_500_000),
                                                  international: Money.from_cents(2_000_000), freight: Money.from_cents(4_500_000))
    end

    it 'lists the national leg CT-es of Arcelor with no export share' do
      expect(dashboard.document_rows.map { |row| [row.id, row[:export_fleet_cents], row[:export_international_cents], row[:export_weight_tons]] })
        .to contain_exactly([national_leg.id, 2_500_000, 0, 0], [international_leg.id, 0, 2_000_000, BigDecimal('32.5')])
    end
  end

  context 'with documents of more than one customer' do
    def rows
      dashboard.customer_rows.map { |row| [row.customer, row.fleet_cents, row.international_cents, row.fleet_percentage, row.international_percentage] }
    end

    let(:arcelor) { { taker_code: 502, taker_name: 'ARCELORMITTAL BRASIL S.A.' } }

    before do
      create(:atua_customer, tenant:, code: 501, customer_group: create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']))
      create(:atua_customer, tenant:, code: 502, customer_group: create(:customer_group, tenant:, name: 'ARCELOR', terms: ['ARCELOR']))
      [['USIMINAS IPATINGA', 1_500_000, 1_800_000], ['USIMINAS CUBATAO', 500_000, 200_000]].each do |taker_name, fleet_cents, international_cents|
        document = create(:atua_transport_document, tenant:, taker_code: 501, taker_name:, freight_cents: fleet_cents + international_cents)
        create(:freight_split, tenant:, transport_document: document, fleet_amount_cents: fleet_cents, international_amount_cents: international_cents)
      end
      create(:atua_transport_document, tenant:, **arcelor, cargo_destination_type: 'export', freight_cents: 4_000_000)
      create(:atua_transport_document, tenant:, **arcelor, document_kind: 'ce', plate: 'INT6R00', freight_cents: 2_000_000)
      create(:atua_transport_document, tenant: other_tenant, **arcelor, document_kind: 'ce', plate: 'INT6R00', freight_cents: 900_000)
    end

    it 'splits the freight of each customer group between the fleet and the export, from the highest freight' do
      expect(rows).to eq([['ARCELOR', 4_000_000, 2_000_000, 67, 33], ['USIMINAS', 2_000_000, 2_000_000, 50, 50]])
    end

    it 'adds up to the totals of the month' do
      expect(dashboard.customer_rows.sum(&:fleet)).to eq(dashboard.totals.fleet)
      expect(dashboard.customer_rows.sum(&:international)).to eq(dashboard.totals.international)
      expect(dashboard.customer_rows.sum(&:freight)).to eq(dashboard.totals.freight)
    end
  end

  context 'with customers out of the groups' do
    before do
      export_ce = { document_kind: 'ce', plate: 'INT6R00' }
      create(:atua_transport_document, tenant:, **export_ce, taker_name: 'ARCELORMITTAL BRASIL S.A.', freight_cents: 0)
      create(:atua_transport_document, tenant:, **export_ce, taker_name: nil, freight_cents: 100_000)
      create(:atua_transport_document, tenant:, **export_ce, taker_name: '', freight_cents: 50_000)
    end

    it 'names them after the taker, joins the ones without a taker and has no percentage without freight' do
      expect(dashboard.customer_rows.map { |row| [row.customer, row.international_cents, row.fleet_percentage, row.international_percentage] })
        .to eq([[I18n.t('dashboards.freight_split.no_customer'), 150_000, 0, 100], ['ARCELORMITTAL BRASIL S.A.', 0, nil, nil]])
    end
  end

  describe '.month' do
    it 'reads the month of the filter' do
      expect(described_class.month('2026-10')).to eq(Date.new(2026, 10, 1))
    end

    it 'falls back to the current month without a valid month' do
      travel_to Time.zone.local(2026, 12, 10, 9) do
        expect(described_class.month(nil)).to eq(Date.new(2026, 12, 1))
        expect(described_class.month('abc')).to eq(Date.new(2026, 12, 1))
      end
    end
  end

  context 'without split CT-es' do
    it 'has zeroed totals and no customer' do
      expect(dashboard.totals).to have_attributes(documents_count: 0, weight_tons: 0, fleet: Money.from_cents(0),
                                                  international: Money.from_cents(0), freight: Money.from_cents(0))
      expect(dashboard.customer_rows).to eq([])
    end
  end
end
