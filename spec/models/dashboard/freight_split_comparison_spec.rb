require 'rails_helper'

RSpec.describe Dashboard::FreightSplitComparison do
  subject(:comparison) { described_class.new(month: Date.new(2026, 10, 1), current: documents_of(october), previous: documents_of(september)) }

  let(:tenant) { create(:tenant) }
  let(:september) { Date.new(2026, 9, 1) }
  let(:october) { Date.new(2026, 10, 1) }
  let(:arcelor_ce) { { document_kind: 'ce', plate: 'INT6R00', taker_code: 502, taker_name: 'ARCELORMITTAL BRASIL S.A.' } }

  def documents_of(month)
    tenant.atua_transport_documents.export_split_documents.by_period(month, month.end_of_month)
  end

  context 'with exports in the month and in the previous month' do
    before do
      usiminas = create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS'])
      create(:atua_customer, tenant:, code: 501, customer_group: usiminas)
      october_cte = create(:atua_transport_document, tenant:, taker_code: 501, taker_name: 'USIMINAS IPATINGA', freight_cents: 3_300_000,
                                                     issued_at: Time.zone.local(2026, 10, 5, 9))
      create(:freight_split, tenant:, transport_document: october_cte, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000,
                             international_amount_cents: 1_800_000)
      september_cte = create(:atua_transport_document, tenant:, taker_code: 501, taker_name: 'USIMINAS IPATINGA', freight_cents: 2_500_000,
                                                       issued_at: Time.zone.local(2026, 9, 30, 22))
      create(:freight_split, tenant:, transport_document: september_cte, weight_tons: BigDecimal('25'), fleet_amount_cents: 1_250_000,
                             international_amount_cents: 1_250_000)
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 2_000_000, weight_tons: BigDecimal('32.5'),
                                       issued_at: Time.zone.local(2026, 10, 20, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 1_000_000, weight_tons: BigDecimal('31'),
                                       issued_at: Time.zone.local(2026, 10, 21, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 900_000, weight_tons: BigDecimal('30'),
                                       issued_at: Time.zone.local(2026, 8, 21, 9))
    end

    it 'sums the export share and the weight of each customer in the month and in the month before it' do
      expect(comparison.customer_rows.map(&:to_h)).to eq(
        [
          { customer: 'ARCELORMITTAL BRASIL S.A.', international_cents: 3_000_000, previous_international_cents: 0,
            weight_tons: BigDecimal('63.5'), previous_weight_tons: 0 },
          { customer: 'USIMINAS', international_cents: 1_800_000, previous_international_cents: 1_250_000,
            weight_tons: BigDecimal('30'), previous_weight_tons: BigDecimal('25') },
        ],
      )
    end

    it 'names the series after the month and the previous month' do
      expect(comparison.international_data).to eq(
        [
          { name: '10/2026', data: { 'ARCELORMITTAL BRASIL S.A.' => 30_000.0, 'USIMINAS' => 18_000.0 } },
          { name: '09/2026', data: { 'ARCELORMITTAL BRASIL S.A.' => 0.0, 'USIMINAS' => 12_500.0 } },
        ],
      )
      expect(comparison.weight_data).to eq(
        [
          { name: '10/2026', data: { 'ARCELORMITTAL BRASIL S.A.' => 63.5, 'USIMINAS' => 30.0 } },
          { name: '09/2026', data: { 'ARCELORMITTAL BRASIL S.A.' => 0.0, 'USIMINAS' => 25.0 } },
        ],
      )
    end
  end

  context 'when a customer only exported in the previous month' do
    before do
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 900_000, weight_tons: BigDecimal('30'),
                                       issued_at: Time.zone.local(2026, 9, 10, 9))
    end

    it 'keeps the customer with nothing in the month' do
      expect(comparison.customer_rows.map(&:to_h)).to eq(
        [{ customer: 'ARCELORMITTAL BRASIL S.A.', international_cents: 0, previous_international_cents: 900_000,
           weight_tons: 0, previous_weight_tons: BigDecimal('30') }],
      )
    end
  end

  context 'without exports in both months' do
    it 'has no customer' do
      expect(comparison).not_to be_any
      expect(comparison.previous_month).to eq(september)
    end
  end
end
