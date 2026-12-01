require 'rails_helper'

RSpec.describe TimeCardsHelper do
  describe '#time_card_hours' do
    it 'formats the minutes as hours and minutes' do
      expect(helper.time_card_hours(6933)).to eq('115:33')
      expect(helper.time_card_hours(0)).to eq('00:00')
    end
  end

  describe '#time_card_day_hours' do
    it 'shows a dash for a day without hours' do
      expect(helper.time_card_day_hours(0)).to eq('-')
      expect(helper.time_card_day_hours(82)).to eq('01:22')
    end
  end

  describe '#time_card_day_punches_text' do
    it 'marks the punches entered by hand' do
      day = build(:time_card_day, punches: %w[08:20 12:04 13:30 19:08], manual_punches: %w[13:30])

      expect(helper.time_card_day_punches_text(day)).to eq('08:20 12:04 13:30* 19:08')
    end
  end
end
