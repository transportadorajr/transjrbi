require 'rails_helper'

RSpec.describe AnticipationRate do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }

  describe 'validations' do
    it 'accepts a percentage from 0 to less than 100' do
      expect(build(:anticipation_rate, percentage: 0)).to be_valid
      expect(build(:anticipation_rate, percentage: -1)).not_to be_valid
      expect(build(:anticipation_rate, percentage: 100)).not_to be_valid
    end

    it 'accepts a single rate of each group per validity' do
      create(:anticipation_rate, tenant:, customer_group: usiminas)

      expect(build(:anticipation_rate, tenant:, customer_group: usiminas)).not_to be_valid
      expect(build(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 2, 1))).to be_valid
      expect(build(:anticipation_rate, tenant:)).to be_valid
    end
  end

  describe '.for_date' do
    let(:october) { build(:anticipation_rate, valid_from: Date.new(2026, 10, 1)) }
    let(:december) { build(:anticipation_rate, valid_from: Date.new(2026, 12, 1)) }

    it 'returns the latest rate already in force on the date' do
      expect(described_class.for_date([december, october], Date.new(2026, 11, 30))).to eq(october)
      expect(described_class.for_date([december, october], Date.new(2026, 12, 1))).to eq(december)
      expect(described_class.for_date([december, october], Date.new(2026, 9, 30))).to be_nil
    end
  end

  describe '.in_force' do
    around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

    it 'returns the rate in force today of each group' do
      create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 10, 1))
      current = create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 9))
      scheduled = create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 10))
      other_group = create(:anticipation_rate, tenant:)

      expect(tenant.anticipation_rates.in_force).to contain_exactly(current, other_group)
      expect(scheduled).to be_scheduled
      expect(current).not_to be_scheduled
    end
  end

  describe '#amount_cents' do
    it 'applies the percentage with its five decimal places, rounding half up' do
      rate = build(:anticipation_rate)

      expect(rate.amount_cents(100_000_000)).to eq(1_236_080)
      expect(rate.amount_cents(1_000_000)).to eq(12_361)
      expect(rate.amount_cents(0)).to eq(0)
    end
  end

  describe '#destroy' do
    it 'removes the expenses calculated with it' do
      rate = create(:anticipation_rate, tenant:, customer_group: usiminas)
      create(:freight_expense, :anticipation, tenant:, anticipation_rate: rate)

      expect { rate.destroy! }.to change(FreightExpense, :count).by(-1)
    end

    it 'keeps a group that has a rate' do
      create(:anticipation_rate, tenant:, customer_group: usiminas)

      expect(usiminas.destroy).to be(false)
    end
  end
end
