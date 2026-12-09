require 'rails_helper'

RSpec.describe InsuranceRateForm do
  around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

  let(:tenant) { create(:tenant) }

  describe '#save' do
    context 'when a new rate is registered' do
      let!(:october) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }

      it 'creates the rate of the validity and recalculates the freight expenses' do
        form = described_class.for_new(tenant)
        form.assign_attributes(valid_from: '2027-01-01', insurance_percentage: '0,03', national_iof_percentage: '7,38',
                               international_insurance_percentage: '0,07', iof_percentage: '6,38')

        expect { expect(form.save).to be(true) }.to change(InsuranceRate, :count).by(1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(InsuranceRate.last).to have_attributes(
          tenant:, valid_from: Date.new(2027, 1, 1), insurance_percentage: BigDecimal('0.03'), national_iof_percentage: BigDecimal('7.38'),
          international_insurance_percentage: BigDecimal('0.07'), iof_percentage: BigDecimal('6.38')
        )
        expect(october.reload.insurance_percentage).to eq(BigDecimal('0.022'))
      end

      it 'rejects a second rate with the same validity' do
        form = described_class.for_new(tenant)
        form.assign_attributes(valid_from: '2026-10-01')

        expect { expect(form.save).to be_falsey }.not_to change(InsuranceRate, :count)
        expect(form.errors.full_messages).to eq(['Vigente a partir de já tem outra alíquota com esta vigência'])
      end

      it 'requires the validity' do
        form = described_class.for_new(tenant)
        form.assign_attributes(valid_from: '')

        expect(form.save).to be_falsey
        expect(form.errors).to be_added(:valid_from, :blank)
      end
    end

    context 'when a rate is changed' do
      let!(:rate) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }

      it 'updates the rate and recalculates the freight expenses' do
        form = described_class.for_insurance_rate(rate)
        form.assign_attributes(valid_from: '2026-10-02', insurance_percentage: '0,025')

        expect { expect(form.save).to be(true) }.to not_change(InsuranceRate, :count)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(rate.reload).to have_attributes(
          valid_from: Date.new(2026, 10, 2), insurance_percentage: BigDecimal('0.025'),
          international_insurance_percentage: BigDecimal('0.065'), iof_percentage: BigDecimal('7.38')
        )
      end

      it 'keeps its own validity without accusing a duplicate' do
        form = described_class.for_insurance_rate(rate)
        form.assign_attributes(insurance_percentage: '0,025')

        expect(form.save).to be(true)
      end

      it 'accepts the percentages with a dot as decimal separator' do
        form = described_class.for_insurance_rate(rate)
        form.assign_attributes(insurance_percentage: '0.03', iof_percentage: '0')

        expect(form.save).to be(true)
        expect(rate.reload).to have_attributes(insurance_percentage: BigDecimal('0.03'), iof_percentage: BigDecimal('0'))
      end

      it 'rejects an IOF typed as text or left blank' do
        form = described_class.for_insurance_rate(rate)
        form.assign_attributes(national_iof_percentage: 'sete', iof_percentage: ' ')

        expect { expect(form.save).to be_falsey }.not_to have_enqueued_job(FreightExpenses::CalculateJob)
        expect(form.errors.full_messages).to contain_exactly(
          'IOF do seguro nacional (%) não é um número',
          'IOF do seguro internacional (%) não pode ficar em branco',
        )
        expect(rate.reload).to have_attributes(national_iof_percentage: BigDecimal('0'), iof_percentage: BigDecimal('7.38'))
      end

      it 'rejects percentages out of range' do
        form = described_class.for_insurance_rate(rate)
        form.assign_attributes(insurance_percentage: 'zero', national_iof_percentage: '-1', international_insurance_percentage: '0',
                               iof_percentage: '100')

        expect { expect(form.save).to be_falsey }.not_to have_enqueued_job(FreightExpenses::CalculateJob)
        expect(form.errors.full_messages).to contain_exactly(
          'Alíquota do seguro (%) deve ser maior que 0 e menor que 100',
          'IOF do seguro nacional (%) deve ser maior ou igual a 0 e menor que 100',
          'Alíquota do seguro internacional (%) deve ser maior que 0 e menor que 100',
          'IOF do seguro internacional (%) deve ser maior ou igual a 0 e menor que 100',
        )
        expect(rate.reload).to have_attributes(insurance_percentage: BigDecimal('0.022'), international_insurance_percentage: BigDecimal('0.065'))
      end
    end
  end

  describe '.for_new' do
    it 'suggests today and the percentages in force, with the IOF formatted for a numeric field' do
      create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1))
      create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1), insurance_percentage: BigDecimal('0.025'),
                              national_iof_percentage: BigDecimal('7.38'), international_insurance_percentage: BigDecimal('0.07'), iof_percentage: BigDecimal('6.38'))
      create(:insurance_rate, tenant:, valid_from: Date.new(2027, 1, 1), insurance_percentage: BigDecimal('0.03'))

      form = described_class.for_new(tenant)

      expect(form).to have_attributes(valid_from: Date.new(2026, 12, 9), insurance_percentage: '0,025', national_iof_percentage: '7.38',
                                      international_insurance_percentage: '0,07', iof_percentage: '6.38')
      expect(form).not_to be_persisted
    end

    it 'suggests the default percentages when the tenant has no rate' do
      form = described_class.for_new(tenant)

      expect(form).to have_attributes(insurance_percentage: '0,022', national_iof_percentage: '0', international_insurance_percentage: '0,065',
                                      iof_percentage: '7.38')
    end
  end

  describe '.for_insurance_rate' do
    it 'fills the form with the validity and the percentages of the rate' do
      rate = create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1), insurance_percentage: BigDecimal('0.025'))

      form = described_class.for_insurance_rate(rate)

      expect(form).to have_attributes(valid_from: Date.new(2026, 10, 1), insurance_percentage: '0,025',
                                      international_insurance_percentage: '0,065', iof_percentage: '7.38')
      expect(form).to be_persisted
    end
  end
end
