require 'rails_helper'

RSpec.describe Dashboard::ThirdPartyReturn do
  subject(:dashboard) do
    described_class.new(tenant.billable_freights, customer_groups: tenant.customer_groups.where(name: 'GERDAU'), vehicle_ownership: VehicleOwnership.for(tenant),
                                                  period: december)
  end

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let(:december) { Date.new(2026, 12, 1)..Date.new(2026, 12, 31) }
  let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
  let!(:alameda) { create(:customer_group, tenant:, name: 'ALAMEDA') }

  def create_document(number:, plate:, freight_cents:, paid_cents: nil, taker_code: 6678, issued_at: Time.zone.local(2026, 12, 3), **attributes)
    create(:atua_transport_document, tenant:, number:, plate:, freight_cents:, taker_code:, issued_at:, **attributes).tap do |document|
      create(:freight_expense, :third_party_freight, tenant:, transport_document: document, amount_cents: paid_cents) if paid_cents
    end
  end

  before do
    create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
    create(:atua_customer, tenant:, code: 477, customer_group: alameda)
  end

  context 'without the own fleet registered' do
    before { create_document(number: '76196', plate: 'MAM5101', freight_cents: 378_388, paid_cents: 276_933) }

    it 'cannot tell the third parties apart, so it lists nothing' do
      expect(dashboard).not_to be_ownership_known
      expect(dashboard).to be_empty
      expect(dashboard.total).to have_attributes(documents_count: 0, gross: Money.from_cents(0), paid: Money.from_cents(0), margin: nil)
    end

    it 'lists the CT-e when Atua says the truck belongs to a third party' do
      Atua::TransportDocument.update_all(vehicle_ownership: 'Terceiro')

      expect(dashboard).to be_ownership_known
      expect(dashboard.total).to have_attributes(documents_count: 1, gross: Money.from_cents(378_388), paid: Money.from_cents(276_933))
    end
  end

  context 'with an own truck missing from the own fleet list' do
    before do
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      create_document(number: '76510', plate: 'APN7H75', freight_cents: 895_327, vehicle_ownership: 'Próprio')
      create_document(number: '76196', plate: 'MAM5101', freight_cents: 378_388, paid_cents: 276_933, vehicle_ownership: 'Agregado')
    end

    it 'does not treat it as third party' do
      expect(dashboard.sorted_rows(nil, nil).map(&:plate)).to eq(%w[MAM5101])
      expect(dashboard.total.pending_count).to eq(0)
    end
  end

  context 'with Gerdau loads carried by third party trucks and by the fleet' do
    before do
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      create_document(number: '76196', plate: 'MAM5101', freight_cents: 378_388, paid_cents: 276_933, driver_name: 'JOAO TERCEIRO')
      create_document(number: '76197', plate: 'MAM-5101', freight_cents: 154_490, paid_cents: 113_067, driver_name: 'JOAO TERCEIRO')
      create_document(number: '76390', plate: 'BOO1099', freight_cents: 439_932, paid_cents: 315_748, driver_name: 'PAULO AGREGADO',
                      issued_at: Time.zone.local(2026, 12, 10))
      create_document(number: '76391', plate: 'BOO1099', freight_cents: 159_395, driver_name: 'PAULO AGREGADO', issued_at: Time.zone.local(2026, 12, 10))
      create_document(number: '76011', plate: 'NLP6A36', freight_cents: 563_713, paid_cents: 100_000)
      create_document(number: '76091', plate: 'RHL2G11', freight_cents: 2_177_112, taker_code: 477)
      create_document(number: '76036', plate: 'MAM5101', freight_cents: 328_968, canceled_at: Time.current)
      create_document(number: '75900', plate: 'MAM5101', freight_cents: 300_000, issued_at: Time.zone.local(2026, 11, 30))
      create(:atua_transport_document, tenant: other_tenant, number: '76196', plate: 'MAM5101', freight_cents: 999_999, taker_code: 6678)
    end

    it 'sums what Gerdau paid, what the third party got and what was left for the company' do
      expect(dashboard.total).to have_attributes(documents_count: 4, gross: Money.from_cents(1_132_205), paid: Money.from_cents(705_748),
                                                 profit: Money.from_cents(426_457), margin: BigDecimal('37.7'), pending_count: 1)
    end

    it 'groups the CT-es by third party plate, leaving the fleet, the other customers and the canceled CT-es out' do
      expect(dashboard.sorted_rows(nil, nil).map { |row| [row.plate, row.driver_names, row.documents_count, row.gross.cents, row.paid.cents, row.profit.cents, row.margin] })
        .to eq([['BOO1099', ['PAULO AGREGADO'], 2, 599_327, 315_748, 283_579, BigDecimal('47.3')],
                ['MAM5101', ['JOAO TERCEIRO'], 2, 532_878, 390_000, 142_878, BigDecimal('26.8')]])
    end

    it 'sorts the plates by the chosen column' do
      expect(dashboard.sorted_rows('plate', 'asc').map(&:plate)).to eq(%w[BOO1099 MAM5101])
      expect(dashboard.sorted_rows('paid', 'desc').map(&:plate)).to eq(%w[MAM5101 BOO1099])
      expect(dashboard.sorted_rows('unknown', 'asc').map(&:plate)).to eq(%w[BOO1099 MAM5101])
    end

    it 'lists every shipment from the latest, flagging the CT-e still without the third party freight' do
      expect(dashboard.documents_list.map { |document| [document.number, document.profit.cents, document.pending?] })
        .to eq([['76391', 159_395, true], ['76390', 124_184, false], ['76197', 41_423, false], ['76196', 101_455, false]])
    end
  end

  context 'with the ICMS guides, the employer INSS and the bank anticipation of the third party loads' do
    let!(:with_guide) { create_document(number: '76196', plate: 'MAM5101', freight_cents: 378_388, paid_cents: 276_933, icms_cents: 45_407) }
    let!(:with_pending_guide) { create_document(number: '76390', plate: 'BOO1099', freight_cents: 439_932, paid_cents: 315_748, icms_cents: 52_792) }

    before do
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      guide = create(:atua_expense, tenant:, history_code: 503, total_cents: 87_407)
      unloading = create(:atua_expense, tenant:, history_code: 72, total_cents: 14_890)
      removed_guide = create(:atua_expense, tenant:, history_code: 503, total_cents: 9_999, removed_from_atua_at: Time.current)
      [guide, unloading, removed_guide].each { |expense| create(:atua_expense_allocation, expense:, transport_document: with_guide) }
      create(:freight_expense, :advance_icms, tenant:, transport_document: with_pending_guide, amount_cents: 52_792)
      create(:freight_expense, :employer_inss, tenant:, transport_document: with_guide, amount_cents: 11_077)
      create(:freight_expense, :anticipation, tenant:, transport_document: with_guide, amount_cents: 4_919)
    end

    it 'subtracts the paid guide, the pending guide and the other costs from the return' do
      expect(dashboard.total).to have_attributes(
        gross: Money.from_cents(818_320), paid: Money.from_cents(592_681), icms: Money.from_cents(140_199), pending_icms: Money.from_cents(52_792),
        employer_inss: Money.from_cents(11_077), anticipation: Money.from_cents(4_919), profit: Money.from_cents(69_444), margin: BigDecimal('8.5')
      )
      expect(dashboard.documents_list.to_h { |document| [document.number, document.profit.cents] }).to eq('76196' => -1_948, '76390' => 71_392)
    end

    context 'with more than one guide still missing' do
      let!(:latest_pending_guide) { create_document(number: '76400', plate: 'MAM5101', freight_cents: 100_000, issued_at: Time.zone.local(2026, 12, 20)) }

      before { create(:freight_expense, :advance_icms, tenant:, transport_document: latest_pending_guide, amount_cents: 12_000) }

      it 'lists only the CT-es without a guide, from the latest' do
        expect(dashboard.missing_guide_documents.map(&:id)).to eq([latest_pending_guide.id, with_pending_guide.id])
        expect(dashboard.missing_guide_documents.sum(Money.from_cents(0), &:pending_icms)).to eq(dashboard.total.pending_icms)
      end
    end

    it 'sorts the plates by each cost' do
      expect(dashboard.sorted_rows('icms', 'desc').map(&:plate)).to eq(%w[MAM5101 BOO1099])
      expect(dashboard.sorted_rows('employer_inss', 'asc').map(&:plate)).to eq(%w[BOO1099 MAM5101])
      expect(dashboard.sorted_rows('anticipation', 'desc').map(&:plate)).to eq(%w[MAM5101 BOO1099])
      expect(dashboard.sorted_rows(nil, nil).map(&:plate)).to eq(%w[BOO1099 MAM5101])
    end
  end
end
