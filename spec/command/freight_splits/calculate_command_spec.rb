require 'rails_helper'

RSpec.describe FreightSplits::CalculateCommand do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }
  let(:other_group) { create(:customer_group, tenant:, name: 'ARCELOR', terms: ['ARCELOR']) }
  let!(:usiminas_customer) { create(:atua_customer, tenant:, code: 501, name: 'USIMINAS', customer_group: usiminas) }
  let!(:arcelor_customer) { create(:atua_customer, tenant:, code: 502, name: 'ARCELORMITTAL', customer_group: other_group) }
  let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }
  let(:ferrosider) do
    { payer_code: 501, origin_city: 'IPATINGA', origin_state: 'MG', recipient_name: 'FERROSIDER S/A', issued_at: Time.zone.local(2026, 12, 3, 8) }
  end

  context 'with transport documents from Ipatinga to Ferrosider paid by Usiminas' do
    let!(:full_freight) { create(:atua_transport_document, tenant:, number: '75139', freight_cents: 3_300_000, weight_tons: BigDecimal('30'), **ferrosider) }
    let!(:in_kg) { create(:atua_transport_document, tenant:, number: '75140', freight_cents: 3_000_000, weight_tons: BigDecimal('28733'), **ferrosider) }
    let!(:cheap) { create(:atua_transport_document, tenant:, number: '75141', freight_cents: 1_000_000, weight_tons: BigDecimal('30'), **ferrosider) }
    let!(:without_weight) { create(:atua_transport_document, tenant:, number: '75142', weight_tons: nil, weight_kg: nil, **ferrosider) }
    let!(:ce) { create(:atua_transport_document, tenant:, number: '75143', document_kind: 'ce', weight_tons: 30, **ferrosider) }
    let!(:other_origin) { create(:atua_transport_document, tenant:, number: '75144', weight_tons: 30, **ferrosider, origin_city: 'CUBATAO', origin_state: 'SP') }
    let!(:other_recipient) { create(:atua_transport_document, tenant:, number: '75145', weight_tons: 30, **ferrosider, recipient_name: 'ACINDAR') }
    let!(:other_payer) { create(:atua_transport_document, tenant:, number: '75146', weight_tons: 30, **ferrosider, payer_code: 502) }
    let!(:canceled) { create(:atua_transport_document, tenant:, number: '75147', weight_tons: 30, canceled_at: Time.current, **ferrosider) }

    it 'gives the international plate the rate per ton and the fleet the rest of the freight' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))

      expect(FreightSplit.count).to eq(3)
      expect(FreightSplit.order(:transport_document_id).map { |split| split_values(split) }).to eq(
        [
          ['75139', BigDecimal('30'), 1_800_000, 1_500_000],
          ['75140', BigDecimal('28.733'), 1_563_350, 1_436_650],
          ['75141', BigDecimal('30'), 0, 1_000_000],
        ],
      )
      expect(FreightSplit.all).to all(have_attributes(tenant:, freight_split_rule: rule, rate_cents: 50_000, international_plate: 'INT6R01',
                                                      international_driver_code: 3, international_driver_name: 'JECI FERREIRA DE SOUZA JUNIOR'))
    end

    it 'gives the whole freight to the export when the rate per ton covers it' do
      described_class.call(tenant)

      expect(cheap.reload.freight_split).to have_attributes(fleet_amount_cents: 0, international_amount_cents: 1_000_000)
    end

    it 'does not split a transport document without freight' do
      cheap.update!(freight_cents: 0)
      described_class.call(tenant)

      expect(cheap.reload.freight_split).to be_nil
    end

    it 'keeps the original transport document unchanged' do
      expect { described_class.call(tenant) }.not_to(change { full_freight.reload.attributes })
    end

    it 'can run again without changing the splits' do
      described_class.call(tenant)

      expect { expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0)) }
        .not_to(change { FreightSplit.order(:id).pluck(:id, :fleet_amount_cents, :updated_at) })
    end

    context 'with a readjusted rate in a later month' do
      let!(:readjusted_rule) { create(:freight_split_rule, tenant:, customer_group: usiminas, rate_cents: 60_000, valid_month: Date.new(2027, 1, 1)) }
      let!(:january) do
        create(:atua_transport_document, tenant:, number: '75150', freight_cents: 3_300_000, weight_tons: 30,
                                         **ferrosider, issued_at: Time.zone.local(2027, 1, 4, 8))
      end

      it 'uses the rate valid in the month of each transport document' do
        described_class.call(tenant)

        expect(full_freight.reload.freight_split).to have_attributes(rate_cents: 50_000, international_amount_cents: 1_500_000)
        expect(january.reload.freight_split).to have_attributes(freight_split_rule: readjusted_rule, rate_cents: 60_000, fleet_amount_cents: 1_500_000,
                                                                international_amount_cents: 1_800_000)
      end
    end

    context 'with a rule from Cubatao whose rate per ton goes to the fleet' do
      let!(:cubatao_rule) do
        create(:freight_split_rule, tenant:, customer_group: usiminas, name: 'Usiminas Cubatão x Ferrosider', origin_city: 'Cubatão',
                                    origin_state: 'SP', rate_cents: 42_000, rate_target_type: 'fleet')
      end
      let(:cubatao) { { **ferrosider, origin_city: 'CUBATAO', origin_state: 'SP' } }
      let!(:cubatao_freight) do
        create(:atua_transport_document, tenant:, number: '76880', freight_cents: 3_104_097, weight_tons: BigDecimal('18.581'), **cubatao)
      end
      let!(:cubatao_cheap) { create(:atua_transport_document, tenant:, number: '76881', freight_cents: 1_000_000, weight_tons: 30, **cubatao) }
      let!(:cubatao_old) do
        create(:atua_transport_document, tenant:, number: '65935', freight_cents: 3_240_000, weight_tons: BigDecimal('11.692'),
                                         **cubatao, issued_at: Time.zone.local(2025, 12, 19, 8))
      end

      before { other_origin.update!(canceled_at: Time.current) }

      it 'gives the fleet the rate per ton and the export the rest, also before the first valid month' do
        described_class.call(tenant)

        expect(cubatao_rule.freight_splits.order(:transport_document_id).map { |split| split_values(split) }).to eq(
          [
            ['76880', BigDecimal('18.581'), 780_402, 2_323_695],
            ['76881', BigDecimal('30'), 1_000_000, 0],
            ['65935', BigDecimal('11.692'), 491_064, 2_748_936],
          ],
        )
        expect(cubatao_freight.reload.freight_split).to have_attributes(rate_cents: 42_000, international_plate: 'INT6R01')
      end

      it 'keeps the rate of the Ipatinga rule with the export' do
        described_class.call(tenant)

        expect(full_freight.reload.freight_split).to have_attributes(freight_split_rule: rule, fleet_amount_cents: 1_800_000,
                                                                     international_amount_cents: 1_500_000)
      end

      it 'recalculates the splits when the rate changes sides' do
        described_class.call(tenant)
        cubatao_rule.update!(rate_target_type: 'international')

        expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))
        expect(cubatao_freight.reload.freight_split).to have_attributes(fleet_amount_cents: 2_323_695, international_amount_cents: 780_402)
      end

      it 'can run again without changing the splits' do
        described_class.call(tenant)

        expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0))
      end
    end

    context 'with a transport document issued before the first valid month' do
      let!(:november) do
        create(:atua_transport_document, tenant:, number: '75151', freight_cents: 3_300_000, weight_tons: 30,
                                         **ferrosider, issued_at: Time.zone.local(2026, 11, 4, 8))
      end

      it 'applies the oldest rate to it' do
        described_class.call(tenant)

        expect(november.reload.freight_split).to have_attributes(fleet_amount_cents: 1_800_000, international_amount_cents: 1_500_000)
      end
    end

    it 'removes the splits when the rule is deactivated' do
      described_class.call(tenant)
      rule.update!(activated: false)

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 3))
      expect(FreightSplit.count).to eq(0)
    end

    context 'with the same transport document in another tenant' do
      let!(:other_tenant) { create(:tenant) }
      let!(:other_usiminas) { create(:customer_group, tenant: other_tenant, name: 'USIMINAS', terms: ['USIMINAS']) }
      let!(:other_customer) { create(:atua_customer, tenant: other_tenant, code: 501, name: 'USIMINAS', customer_group: other_usiminas) }
      let!(:other_document) do
        create(:atua_transport_document, tenant: other_tenant, number: '75139', freight_cents: 3_300_000, weight_tons: 30, **ferrosider)
      end

      it 'does not split the transport documents of the other tenant' do
        described_class.call(tenant)

        expect(FreightSplit.distinct.pluck(:tenant_id)).to eq([tenant.id])
        expect(other_document.reload.freight_split).to be_nil
      end
    end
  end

  def split_values(split)
    [split.transport_document.number, split.weight_tons, split.fleet_amount_cents, split.international_amount_cents]
  end
end
