require 'rails_helper'

RSpec.describe InsuranceRate do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'requires the validity and the percentages' do
      rate = described_class.new(tenant:, valid_from: nil, insurance_percentage: 0, national_iof_percentage: 100,
                                 international_insurance_percentage: 100, iof_percentage: -1)

      expect(rate).not_to be_valid
      expect(rate.errors.attribute_names).to contain_exactly(:valid_from, :insurance_percentage, :national_iof_percentage,
                                                             :international_insurance_percentage, :iof_percentage)
    end

    it 'accepts an IOF of zero' do
      expect(build(:insurance_rate, tenant:, iof_percentage: 0, national_iof_percentage: 0)).to be_valid
    end

    it 'accepts a single rate per validity of each tenant' do
      create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1))

      expect(build(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1))).not_to be_valid
      expect(build(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1))).to be_valid
      expect(build(:insurance_rate, tenant: create(:tenant), valid_from: Date.new(2026, 10, 1))).to be_valid
    end
  end

  describe '.for_date' do
    let(:october) { build(:insurance_rate, valid_from: Date.new(2026, 10, 1)) }
    let(:december) { build(:insurance_rate, valid_from: Date.new(2026, 12, 1)) }
    let(:rates) { [december, october] }

    it 'picks the latest rate already in force on the date' do
      expect(described_class.for_date(rates, Date.new(2026, 11, 30))).to eq(october)
      expect(described_class.for_date(rates, Date.new(2026, 12, 1))).to eq(december)
      expect(described_class.for_date(rates, Date.new(2027, 3, 1))).to eq(december)
    end

    it 'picks the first rate for a date before every validity' do
      expect(described_class.for_date(rates, Date.new(2026, 9, 15))).to eq(october)
    end

    it 'picks nothing without rates' do
      expect(described_class.for_date([], Date.new(2026, 9, 15))).to be_nil
    end
  end

  describe '.current' do
    around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

    it 'picks the rate in force today, ignoring the scheduled ones and other tenants' do
      create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1))
      in_force = create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 9))
      create(:insurance_rate, tenant:, valid_from: Date.new(2027, 1, 1))
      create(:insurance_rate, valid_from: Date.new(2026, 12, 5))

      expect(described_class.current(tenant)).to eq(in_force)
    end
  end

  describe '#destroy' do
    let!(:october) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }
    let!(:december) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1)) }
    let!(:january) { create(:insurance_rate, tenant:, valid_from: Date.new(2027, 1, 1)) }

    it 'hands the insurance of a later rate to the rate right before it' do
      expense = create(:freight_expense, :insurance, tenant:, insurance_rate: january)

      expect { january.destroy }.to change(described_class, :count).by(-1)

      expect(expense.reload.insurance_rate).to eq(december)
    end

    it 'keeps the first rate, which covers the transport documents issued before the others' do
      create(:freight_expense, :insurance, tenant:, insurance_rate: october)

      expect { october.destroy }.not_to change(described_class, :count)

      expect(october.errors.full_messages).to eq(
        ['A primeira alíquota de seguro não pode ser excluída, porque ela vale para todos os CT-es emitidos antes das outras ' \
         'vigências. Altere os percentuais dela se precisar corrigir.'],
      )
    end

    it 'tells the first rate apart from the later ones' do
      expect([october, december, january].map(&:first?)).to eq([true, false, false])
    end
  end

  describe 'calculation' do
    let(:rate) { build(:insurance_rate) }

    it 'calculates the insurance over the base rounding half up to cents' do
      expect(rate.insurance_cents(894_502)).to eq(197)
      expect(rate.insurance_cents(227_273)).to eq(50)
    end

    it 'calculates the international insurance over the base rounding half up to cents' do
      expect(rate.international_insurance_cents(894_502)).to eq(581)
      expect(rate.international_insurance_cents(0)).to eq(0)
    end

    it 'calculates the IOF over the insurance' do
      expect(rate.iof_cents(197)).to eq(15)
      expect(rate.iof_cents(0)).to eq(0)
    end

    it 'calculates the IOF over the national insurance' do
      rate.national_iof_percentage = BigDecimal('7.38')

      expect(rate.national_iof_cents(185)).to eq(14)
      expect(rate.national_iof_cents(0)).to eq(0)
    end
  end
end
