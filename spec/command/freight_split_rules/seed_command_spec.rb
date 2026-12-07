require 'rails_helper'

RSpec.describe FreightSplitRules::SeedCommand do
  let(:tenant) { create(:tenant) }

  context 'when the tenant has the Usiminas group' do
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }
    let!(:usiminas_customer) { create(:atua_customer, tenant:, code: 501, name: 'USIMINAS', customer_group: usiminas) }
    let!(:international_trip) do
      create(:atua_transport_document, tenant:, number: '4401', document_kind: 'ce', driver_code: 3,
                                       driver_name: 'JECI FERREIRA DE SOUZA JUNIOR', plate: 'INT6R00')
    end
    let!(:ferrosider) do
      create(:atua_transport_document, tenant:, number: '75139', payer_code: 501, origin_city: 'IPATINGA', origin_state: 'MG',
                                       recipient_name: 'FERROSIDER S/A', freight_cents: 3_300_000, weight_tons: 30)
    end

    it 'creates the Ferrosider split rule and splits the transport documents' do
      expect { described_class.call(tenant) }.to change(FreightSplitRule, :count).by(1).and change(FreightSplit, :count).by(1)

      expect(FreightSplitRule.last).to have_attributes(
        tenant:, customer_group: usiminas, name: 'Usiminas x Ferrosider', origin_city: 'Ipatinga', origin_state: 'MG',
        recipient_terms: %w[FERROSIDER], rate_cents: 50_000, valid_month: Date.new(2026, 12, 1), international_plate: 'INT6R01',
        international_driver_code: 3, international_driver_name: 'JECI FERREIRA DE SOUZA JUNIOR', activated?: true
      )
      expect(ferrosider.reload.freight_split).to have_attributes(fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
    end

    it 'does nothing when the tenant already has a split rule' do
      described_class.call(tenant)

      expect { described_class.call(tenant) }.not_to change(FreightSplitRule, :count)
    end
  end

  context 'when the tenant has no Usiminas group' do
    it 'does not create a rule' do
      expect { described_class.call(tenant) }.not_to change(FreightSplitRule, :count)
    end
  end
end
