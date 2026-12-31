require 'rails_helper'

RSpec.describe FreightSplitRule do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }

  describe 'validations' do
    it 'requires the origin, the international plate and driver and a positive rate' do
      rule = described_class.new(tenant:, customer_group: usiminas, name: 'Rateio', valid_month: Date.new(2026, 12, 1), rate_cents: 0)

      expect(rule).not_to be_valid
      expect(rule.errors.attribute_names).to contain_exactly(:origin_city, :origin_state, :international_plate, :international_driver_name,
                                                             :rate_cents)
    end
  end

  describe '#serves?' do
    let(:rule) { build(:freight_split_rule, tenant:, customer_group: usiminas) }

    it 'matches the group, the origin and a recipient term ignoring case, accents and punctuation' do
      expect(rule.serves?(usiminas.id, 'IPATINGA', 'mg', 'FERROSIDER S/A')).to be(true)
      expect(rule.serves?(usiminas.id, 'Ipatinga', 'MG', 'Ferro-Sider Ltda')).to be(true)
    end

    it 'does not match another group, origin or recipient' do
      expect(rule.serves?(usiminas.id + 1, 'IPATINGA', 'MG', 'FERROSIDER S/A')).to be(false)
      expect(rule.serves?(usiminas.id, 'CUBATAO', 'SP', 'FERROSIDER S/A')).to be(false)
      expect(rule.serves?(usiminas.id, 'IPATINGA', 'MG', 'ACINDAR')).to be(false)
      expect(rule.serves?(usiminas.id, 'IPATINGA', 'MG', nil)).to be(false)
    end
  end

  describe '#rate_target_type' do
    it 'gives the rate per ton to the export unless told otherwise' do
      expect(described_class.new).to be_rate_target_type_international
      expect(build(:freight_split_rule, rate_target_type: 'unknown')).not_to be_valid
    end
  end

  describe '#split_amounts' do
    context 'when the rate per ton goes to the export' do
      let(:rule) { build(:freight_split_rule, rate_cents: 50_000) }

      it 'gives the weight times the rate to the export and the rest to the fleet' do
        expect(rule.split_amounts(BigDecimal('28.733'), 3_000_000)).to eq(fleet_amount_cents: 1_563_350, international_amount_cents: 1_436_650)
      end

      it 'never gives more than the freight to the export' do
        expect(rule.split_amounts(BigDecimal('30'), 1_000_000)).to eq(fleet_amount_cents: 0, international_amount_cents: 1_000_000)
      end
    end

    context 'when the rate per ton goes to the fleet' do
      let(:rule) { build(:freight_split_rule, rate_cents: 42_000, rate_target_type: 'fleet') }

      it 'gives the weight times the rate to the fleet and the rest to the export' do
        expect(rule.split_amounts(BigDecimal('18.581'), 3_104_097)).to eq(fleet_amount_cents: 780_402, international_amount_cents: 2_323_695)
      end

      it 'never gives more than the freight to the fleet' do
        expect(rule.split_amounts(BigDecimal('30'), 1_000_000)).to eq(fleet_amount_cents: 1_000_000, international_amount_cents: 0)
      end
    end
  end

  describe '.driver_code_for' do
    let!(:old_trip) do
      create(:atua_transport_document, tenant:, driver_code: 2, driver_name: 'JECI FERREIRA DE SOUZA JUNIOR', issued_at: Time.zone.local(2026, 1, 1))
    end
    let!(:latest_trip) do
      create(:atua_transport_document, tenant:, driver_code: 3, driver_name: 'JECI FERREIRA DE SOUZA JUNIOR', issued_at: Time.zone.local(2026, 11, 1))
    end

    it 'finds the code of the driver by the name on the latest CT-e' do
      expect(described_class.driver_code_for(tenant, 'JECI FERREIRA DE SOUZA JUNIOR')).to eq(3)
      expect(described_class.driver_code_for(tenant, 'OUTRO')).to be_nil
    end
  end

  describe 'export columns' do
    it 'has a header for every exported column' do
      columns = %w[name origin_city origin_state recipient_terms rate_cents rate_target_type valid_month international_plate
                   international_driver_code international_driver_name activated_at]

      expect(columns.map { |name| Export::Column.for(described_class, name) }).to all(be_translated)
    end
  end
end
