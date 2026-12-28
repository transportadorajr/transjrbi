require 'rails_helper'

RSpec.describe TruckDestinationFilterForm do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  it 'covers seven days from today, or from the informed start' do
    expect(described_class.new.period).to eq(Date.new(2026, 12, 14)..Date.new(2026, 12, 20))
    expect(described_class.new(start_date: '2026-12-20', end_date: 'x').period).to eq(Date.new(2026, 12, 20)..Date.new(2026, 12, 26))
  end

  it 'rejects an inverted period and one longer than 31 days' do
    inverted = described_class.new(start_date: '2026-12-20', end_date: '2026-12-19')
    long = described_class.new(start_date: '2026-12-14', end_date: '2027-01-14')

    expect(inverted).not_to be_valid
    expect(inverted.errors.of_kind?(:end_date, :before_start_date)).to be(true)
    expect(long).not_to be_valid
    expect(long.errors.full_messages).to eq(['Chegada até deve ficar em até 31 dias a partir da data inicial'])
    expect(described_class.new(start_date: '2026-12-14', end_date: '2027-01-13')).to be_valid
  end

  it 'keeps only the rows of the chosen region' do
    rows = [Struct.new(:region_key).new('1'), Struct.new(:region_key).new('RJ-unknown')]

    expect(described_class.new(region: 'RJ-unknown').in_region(rows)).to eq([rows.last])
    expect(described_class.new(region: '').in_region(rows)).to eq(rows)
  end
end
