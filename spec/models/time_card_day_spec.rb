require 'rails_helper'

RSpec.describe TimeCardDay do
  let!(:time_card) { create(:time_card) }

  describe 'validations' do
    it 'keeps a single day per employee and date' do
      create(:time_card_day, time_card:, date: Date.new(2026, 11, 3))
      day = build(:time_card_day, time_card:, date: Date.new(2026, 11, 3))

      expect(day).not_to be_valid
      expect(day.errors.full_messages).to eq(['Data já está em uso'])
    end

    it 'requires a known status' do
      day = build(:time_card_day, time_card:, status_type: 'vacation')

      expect(day).not_to be_valid
      expect(day.errors.full_messages).to eq(['Situação não está incluído na lista'])
    end
  end

  describe '#status_type_name' do
    it 'translates the status' do
      expect(build(:time_card_day, status_type: 'medical_certificate').status_type_name).to eq('Atestado')
    end
  end

  describe '#manual_punch?' do
    it 'tells whether the punch was entered by hand' do
      day = build(:time_card_day, punches: %w[08:00 12:00], manual_punches: %w[12:00])

      expect(day.manual_punch?('12:00')).to be(true)
      expect(day.manual_punch?('08:00')).to be(false)
    end
  end
end
