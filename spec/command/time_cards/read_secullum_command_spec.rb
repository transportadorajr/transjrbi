require 'rails_helper'

RSpec.describe TimeCards::ReadSecullumCommand do
  let(:days) do
    [
      ['03/11/2026 - Ter', '08:15', '12:10', '13:27', '21:07', '08:00', nil, '03:35', nil, '00:11'],
      ['09/11/2026 - Seg', 'FALTA', 'FALTA', nil, nil, nil, '08:00'],
      ['14/11/2026 - Sáb', 'FOLGA', 'FOLGA', 'FOLGA', 'FOLGA'],
      ['15/11/2026 - Fer', 'Feriado', 'Feriado', 'Feriado', 'Feriado'],
      ['16/11/2026 - Seg', '08:20', '12:04', '13:30*', '19:08', '08:00', nil, '01:22'],
      ['18/11/2026 - Qua', 'ATESTAD', 'ATESTAD', '13:32', '18:00', nil, nil, '04:28'],
      ['22/11/2026 - Dom'],
    ]
  end

  describe '.call' do
    it 'reads the employee, the period, every day and the totals of the time card' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '529.982.247-25', registration: '8', days:,
                                     totals: ['115:33', '12:27', '36:52', '00:00', '00:11'])

      cards = described_class.call(path, '.xlsx')

      expect(cards.size).to eq(1)
      expect(cards.first).to have_attributes(
        name: 'JOAO DA SILVA', legal_id: '529.982.247-25', registration: '8', start_on: Date.new(2026, 11, 1), end_on: Date.new(2026, 11, 30),
        totals: { normal_minutes: 6933, absence_minutes: 747, overtime_50_minutes: 2212, overtime_100_minutes: 0, night_minutes: 11 }
      )
      expect(cards.first.days.map { |day| [day.date, day.status_type, day.punches, day.manual_punches, day.minutes.values] }).to eq(
        [
          [Date.new(2026, 11, 3), :worked, %w[08:15 12:10 13:27 21:07], [], [480, 0, 215, 0, 11]],
          [Date.new(2026, 11, 9), :absence, [], [], [0, 480, 0, 0, 0]],
          [Date.new(2026, 11, 14), :day_off, [], [], [0, 0, 0, 0, 0]],
          [Date.new(2026, 11, 15), :holiday, [], [], [0, 0, 0, 0, 0]],
          [Date.new(2026, 11, 16), :worked, %w[08:20 12:04 13:30 19:08], %w[13:30], [480, 0, 82, 0, 0]],
          [Date.new(2026, 11, 18), :medical_certificate, %w[13:32 18:00], [], [0, 0, 268, 0, 0]],
          [Date.new(2026, 11, 22), :unrecorded, [], [], [0, 0, 0, 0, 0]],
        ],
      )
    end

    it 'adds the days up when the time card has no totals row' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '52998224725', days:)

      totals = described_class.call(path, '.xlsx').first.totals

      expect(totals).to eq(normal_minutes: 960, absence_minutes: 480, overtime_50_minutes: 565, overtime_100_minutes: 0, night_minutes: 11)
    end

    it 'reads every time card of a file with more than one employee' do
      path = secullum_time_card_file({ name: 'JOAO DA SILVA', legal_id: '52998224725', days: days.first(1) },
                                     { name: 'ANA PAULA', legal_id: '11144477735', period: '01/10/2026 até 31/10/2026',
                                       days: [['01/10/2026 - Qui', '08:00', '12:00', '13:00', '17:00', '08:00']] })

      cards = described_class.call(path, '.xlsx')

      expect(cards.map { |card| [card.name, card.legal_id, card.start_on, card.days.map(&:date)] }).to eq(
        [
          ['JOAO DA SILVA', '52998224725', Date.new(2026, 11, 1), [Date.new(2026, 11, 3)]],
          ['ANA PAULA', '11144477735', Date.new(2026, 10, 1), [Date.new(2026, 10, 1)]],
        ],
      )
    end

    it 'reads the punches and hours stored as Excel times' do
      path = secullum_time_card_file(name: 'JOAO DA SILVA', legal_id: '52998224725',
                                     days: [['03/11/2026 - Ter', 0.34375, 0.5, 0.5625, 0.75, 0.3333333333, nil, 0.0625]])

      day = described_class.call(path, '.xlsx').first.days.first

      expect(day).to have_attributes(status_type: :worked, punches: %w[08:15 12:00 13:30 18:00])
      expect(day.minutes).to include(normal_minutes: 480, overtime_50_minutes: 90)
    end

    it 'returns nothing for a spreadsheet that is not a time card' do
      path = xlsx_file([%w[Cliente Origem], %w[17469701006612 IPATINGA]])

      expect(described_class.call(path, '.xlsx')).to eq([])
    end
  end
end
