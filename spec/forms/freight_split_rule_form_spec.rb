require 'rails_helper'

RSpec.describe FreightSplitRuleForm do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
  let(:attributes) do
    { customer_group_id: usiminas.id, name: ' Usiminas x Ferrosider ', origin_city: ' Ipatinga ', origin_state: 'mg',
      recipient_terms: "FERROSIDER\n ferrosider \n\nACINDAR", valid_month: '2026-12', rate: '500,00', international_plate: 'int-6r01',
      international_driver_name: 'jeci ferreira de souza junior', active: '1' }
  end

  describe '#save' do
    before do
      create(:atua_transport_document, tenant:, driver_code: 3, driver_name: 'JECI FERREIRA DE SOUZA JUNIOR')
    end

    it 'creates an active rule, finds the international driver code and recalculates the splits' do
      form = described_class.new(tenant:, **attributes)

      expect { expect(form.save).to be(true) }.to change(FreightSplitRule, :count).by(1)
        .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

      expect(FreightSplitRule.last).to have_attributes(
        tenant:, customer_group: usiminas, name: 'Usiminas x Ferrosider', origin_city: 'Ipatinga', origin_state: 'MG',
        recipient_terms: %w[FERROSIDER ACINDAR], valid_month: Date.new(2026, 12, 1), rate_cents: 50_000, rate_target_type: 'international', international_plate: 'INT6R01',
        international_driver_name: 'JECI FERREIRA DE SOUZA JUNIOR', international_driver_code: 3, activated?: true
      )
    end

    context 'with a registered rule' do
      let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }

      it 'updates the rule and loads it back into the form' do
        form = described_class.for_freight_split_rule(rule)

        expect(form).to have_attributes(valid_month: '2026-12', rate: '500,00', recipient_terms: 'FERROSIDER', rate_target_type: 'international', active: true)

        form.assign_attributes(rate: '550,00', rate_target_type: 'fleet', active: '0')

        expect(form.save).to be(true)
        expect(rule.reload).to have_attributes(rate_cents: 55_000, rate_target_type: 'fleet', activated?: false)
      end
    end
  end

  describe 'validations' do
    it 'requires every field and a positive rate in a valid month' do
      form = described_class.new(tenant:, valid_month: '12/2026', rate: '0', origin_state: 'MGS')

      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to contain_exactly(:customer_group_id, :name, :origin_city, :origin_state, :recipient_terms,
                                                             :valid_month, :rate, :international_plate, :international_driver_name)
      expect(form.errors[:valid_month]).to eq(['não é um mês válido'])
    end

    it 'requires a known target for the rate per ton' do
      expect(described_class.new(tenant:, **attributes, rate_target_type: 'fleet')).to be_valid

      ['', 'unknown'].each do |rate_target_type|
        form = described_class.new(tenant:, **attributes, rate_target_type:)

        expect(form).not_to be_valid
        expect(form.errors.attribute_names).to eq([:rate_target_type])
      end
    end

    context 'with a group of another tenant' do
      let!(:stranger_group) { create(:customer_group) }

      it 'rejects the group' do
        form = described_class.new(tenant:, **attributes, customer_group_id: stranger_group.id)

        expect(form).not_to be_valid
        expect(form.errors[:customer_group_id]).to eq(['não pertence a esta empresa'])
      end
    end

    context 'with an active rule for the same origin, group and recipient' do
      let!(:december_rule) { create(:freight_split_rule, tenant:, customer_group: usiminas, valid_month: Date.new(2026, 12, 1)) }

      it 'rejects another rule in the same month' do
        form = described_class.new(tenant:, **attributes)

        expect(form).not_to be_valid
        expect(form.errors[:recipient_terms]).to eq(['já estão em outro rateio ativo desta origem e grupo nesta vigência'])
      end

      it 'accepts a new rate in a later month' do
        expect(described_class.new(tenant:, **attributes, valid_month: '2027-01')).to be_valid
      end
    end
  end
end
