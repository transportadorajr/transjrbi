require 'rails_helper'

RSpec.describe TimeCard do
  let!(:tenant) { create(:tenant) }
  let!(:employee) { create(:employee, tenant:, name: 'JOSE SILVA') }

  describe 'validations' do
    it 'does not end before it starts' do
      time_card = build(:time_card, employee:, start_on: Date.new(2026, 11, 30), end_on: Date.new(2026, 11, 1))

      expect(time_card).not_to be_valid
      expect(time_card.errors.full_messages).to eq(['Fim do período deve ser igual ou posterior ao início do período'])
    end

    it 'keeps a single time card per employee and start date' do
      create(:time_card, employee:)
      time_card = build(:time_card, employee:)

      expect(time_card).not_to be_valid
      expect(time_card.errors.full_messages).to eq(['Período já está em uso'])
    end

    it 'does not accept negative hours' do
      time_card = build(:time_card, employee:, overtime_50_minutes: -1)

      expect(time_card).not_to be_valid
      expect(time_card.errors.full_messages).to eq(['Extras 50% deve ser maior ou igual a 0'])
    end
  end

  describe '.by_month' do
    it 'keeps the time cards whose period overlaps the month' do
      november = create(:time_card, employee:)
      create(:time_card, employee:, start_on: Date.new(2026, 10, 1))

      expect(described_class.by_month('2026-11')).to eq([november])
    end
  end

  describe '.by_name' do
    it 'keeps the time cards of the employees with the name' do
      jose = create(:time_card, employee:)
      create(:time_card, employee: create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735'))

      expect(described_class.by_name('jose')).to eq([jose])
    end
  end

  describe '.by_company_type' do
    it 'keeps the time cards of the employees of the company' do
      create(:time_card, employee:)
      mme = create(:time_card, employee: create(:employee, tenant:, legal_id: '11144477735', company_type: 'mme'))

      expect(described_class.by_company_type('mme')).to eq([mme])
    end
  end

  describe '.latest_month' do
    it 'returns the month of the latest time card' do
      create(:time_card, employee:, start_on: Date.new(2026, 10, 1))
      create(:time_card, employee:, start_on: Date.new(2026, 11, 1))

      expect(described_class.latest_month(described_class.all)).to eq('2026-11')
    end

    it 'returns the current month when there is no time card' do
      travel_to(Time.zone.local(2026, 12, 1, 10)) do
        expect(described_class.latest_month(described_class.all)).to eq('2026-12')
      end
    end
  end

  describe '.totals' do
    it 'adds up the hours of the time cards' do
      create(:time_card, employee:, normal_minutes: 480, absence_minutes: 60, overtime_50_minutes: 30, overtime_100_minutes: 10, night_minutes: 5)
      create(:time_card, employee:, start_on: Date.new(2026, 10, 1), normal_minutes: 120, overtime_50_minutes: 15)

      expect(described_class.totals(described_class.order(:start_on))).to eq(
        normal_minutes: 600, absence_minutes: 60, overtime_50_minutes: 45, overtime_100_minutes: 10, night_minutes: 5,
      )
    end

    it 'returns zero hours when there is no time card' do
      expect(described_class.totals(described_class.all).values).to eq([0, 0, 0, 0, 0])
    end
  end

  describe '#days' do
    it 'lists the days in date order' do
      time_card = create(:time_card, employee:)
      later = create(:time_card_day, time_card:, date: Date.new(2026, 11, 10))
      earlier = create(:time_card_day, time_card:, date: Date.new(2026, 11, 2))

      expect(time_card.days).to eq([earlier, later])
    end
  end
end
