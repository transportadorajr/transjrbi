require 'rails_helper'

RSpec.describe Dashboard::FreightSplitMonth do
  subject(:dashboard) { described_class.new(documents, rules:) }

  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }
  let(:arcelor) { create(:customer_group, tenant:, name: 'ARCELOR', terms: ['ARCELOR']) }
  let(:rules) { tenant.freight_split_rules.activated.to_a }
  let(:documents) do
    tenant.atua_transport_documents.export_split_month_candidates([usiminas.id]).by_period(Date.new(2026, 12, 1), Date.new(2026, 12, 31))
  end
  let(:ferrosider) do
    { payer_code: 501, taker_name: 'USIMINAS IPATINGA', origin_city: 'IPATINGA', origin_state: 'MG', recipient_name: 'FERROSIDER S/A',
      weight_tons: BigDecimal('30'), issued_at: Time.zone.local(2026, 12, 3, 8) }
  end

  before do
    create(:atua_customer, tenant:, code: 501, name: 'USIMINAS', customer_group: usiminas)
    create(:atua_customer, tenant:, code: 502, name: 'ARCELORMITTAL', customer_group: arcelor)
    create(:freight_split_rule, tenant:, customer_group: usiminas)
  end

  context 'with split and unsplit CT-es of the customers with a split rule' do
    let!(:split) { create(:atua_transport_document, tenant:, number: '75139', freight_cents: 3_300_000, **ferrosider) }
    let!(:without_freight) { create(:atua_transport_document, tenant:, number: '75141', freight_cents: 0, **ferrosider) }
    let!(:without_weight) { create(:atua_transport_document, tenant:, number: '75142', **ferrosider, weight_tons: nil, weight_kg: nil) }
    let!(:other_recipient) do
      create(:atua_transport_document, tenant:, number: '75145', freight_cents: 2_500_000, **ferrosider, recipient_name: 'ACINDAR')
    end
    let!(:other_origin) do
      create(:atua_transport_document, tenant:, number: '75144', freight_cents: 2_000_000, **ferrosider, taker_name: 'USIMINAS CUBATAO',
                                       origin_city: 'CUBATAO', origin_state: 'SP')
    end

    before do
      create(:atua_transport_document, tenant:, number: '75146', **ferrosider, payer_code: 502)
      create(:atua_transport_document, tenant:, number: '75147', **ferrosider, issued_at: Time.zone.local(2026, 11, 30, 8))
      FreightSplits::CalculateCommand.call(tenant)
    end

    it 'sums the split and the unsplit CT-es of each customer from the largest freight' do
      expect(dashboard.customer_rows.map(&:to_h)).to eq(
        [
          { customer: 'USIMINAS IPATINGA', split_count: 1, unsplit_count: 3, split_freight_cents: 3_300_000, unsplit_freight_cents: 2_555_504,
            international_cents: 1_500_000 },
          { customer: 'USIMINAS CUBATAO', split_count: 0, unsplit_count: 1, split_freight_cents: 0, unsplit_freight_cents: 2_000_000,
            international_cents: 0 },
        ],
      )
    end

    it 'tells whether the split applies to each customer' do
      expect(dashboard.customer_rows.map(&:split_status)).to eq(%i[partial not_applied])
    end

    it 'sorts the customers by name and by the smallest freight' do
      expect(dashboard.customer_rows(sort: 'customer', direction: 'asc').map(&:customer)).to eq(['USIMINAS CUBATAO', 'USIMINAS IPATINGA'])
      expect(dashboard.customer_rows(sort: 'customer', direction: 'desc').map(&:customer)).to eq(['USIMINAS IPATINGA', 'USIMINAS CUBATAO'])
      expect(dashboard.customer_rows(sort: 'total', direction: 'asc').map(&:customer)).to eq(['USIMINAS CUBATAO', 'USIMINAS IPATINGA'])
    end

    it 'sums every customer of the month' do
      expect(dashboard.totals).to have_attributes(split_count: 1, unsplit_count: 4, documents_count: 5, split_freight: Money.from_cents(3_300_000),
                                                  unsplit_freight: Money.from_cents(4_555_504), international: Money.from_cents(1_500_000),
                                                  total_freight: Money.from_cents(7_855_504))
    end

    it 'lists only the unsplit CT-es' do
      expect(dashboard.unsplit_documents).to contain_exactly(without_freight, without_weight, other_recipient, other_origin)
    end

    it 'tells why each CT-e was not split' do
      expect(dashboard.unsplit_documents.index_by(&:number).transform_values { |document| dashboard.unsplit_reason(document) }).to eq(
        '75141' => :no_freight, '75142' => :no_weight, '75144' => :origin, '75145' => :recipient,
      )
    end
  end

  context 'with export CEs of Arcelor in the month' do
    let(:arcelor_ce) do
      { document_kind: 'ce', plate: 'INT6R00', payer_code: 502, taker_name: 'ARCELORMITTAL BRASIL S.A.', origin_city: 'FOZ DO IGUACU',
        origin_state: 'PR', issued_at: Time.zone.local(2026, 12, 4, 8) }
    end
    let!(:split) { create(:atua_transport_document, tenant:, number: '75139', freight_cents: 3_300_000, **ferrosider) }
    let!(:unsplit) do
      create(:atua_transport_document, tenant:, number: '75145', freight_cents: 2_500_000, **ferrosider, recipient_name: 'ACINDAR')
    end

    before do
      create(:atua_transport_document, tenant:, number: '9001', freight_cents: 2_000_000, **arcelor_ce)
      create(:atua_transport_document, tenant:, number: '9002', freight_cents: 1_000_000, **arcelor_ce)
      create(:atua_transport_document, tenant:, number: '9003', freight_cents: 900_000, **arcelor_ce, canceled_at: Time.zone.local(2026, 12, 5))
      create(:atua_transport_document, tenant:, number: '9004', freight_cents: 800_000, **arcelor_ce, issued_at: Time.zone.local(2026, 11, 30, 8))
      FreightSplits::CalculateCommand.call(tenant)
    end

    it 'counts the CEs of Arcelor as exported with their whole freight' do
      expect(dashboard.customer_rows.map(&:to_h)).to eq(
        [
          { customer: 'USIMINAS IPATINGA', split_count: 1, unsplit_count: 1, split_freight_cents: 3_300_000, unsplit_freight_cents: 2_500_000,
            international_cents: 1_500_000 },
          { customer: 'ARCELORMITTAL BRASIL S.A.', split_count: 2, unsplit_count: 0, split_freight_cents: 3_000_000, unsplit_freight_cents: 0,
            international_cents: 3_000_000 },
        ],
      )
      expect(dashboard.customer_rows.map(&:split_status)).to eq(%i[partial applied])
    end

    it 'leaves the CEs of Arcelor out of the unsplit CT-es' do
      expect(dashboard.unsplit_documents).to contain_exactly(unsplit)
    end
  end

  context 'without CT-es in the month' do
    it 'has no customer and zeroed totals' do
      expect(dashboard.customer_rows).to eq([])
      expect(dashboard.totals).to have_attributes(documents_count: 0, total_freight: Money.from_cents(0), international: Money.from_cents(0))
    end
  end
end
