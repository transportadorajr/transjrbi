require 'rails_helper'

RSpec.describe TruckGroupPlate do
  let!(:truck_group) { create(:truck_group) }

  def period(started_on = nil, ended_on = nil, plate: 'BAV5A04')
    build(:truck_group_plate, truck_group:, plate:, started_on:, ended_on:)
  end

  it 'requires a plate and an end that is not before the start' do
    invalid = period(Date.new(2026, 12, 2), Date.new(2026, 12, 1), plate: nil)

    expect(invalid).not_to be_valid
    expect(invalid.errors).to be_of_kind(:plate, :blank)
    expect(invalid.errors).to be_of_kind(:ended_on, :greater_than_or_equal_to)
  end

  it 'covers from the first to the last day, both included' do
    dated = period(Date.new(2026, 11, 1), Date.new(2026, 11, 20))

    expect([[10, 31], [11, 1], [11, 20], [11, 21]].map { |month, day| dated.covers?(Date.new(2026, month, day)) }).to eq([false, true, true, false])
    expect(period.covers?(Date.new(2020, 1, 1))).to be(true)
  end

  it 'overlaps only a period of the same plate that shares a day' do
    leaving = period(nil, Date.new(2026, 11, 20))

    expect(leaving.overlaps?(period(Date.new(2026, 11, 20)))).to be(true)
    expect(leaving.overlaps?(period(Date.new(2026, 11, 21)))).to be(false)
    expect(leaving.overlaps?(period(plate: 'EVO8C24'))).to be(false)
    expect(period.overlaps?(period)).to be(true)
  end

  it 'lists the current plates before the ones that left' do
    old = period(nil, Date.new(2026, 10, 1)).tap(&:save!)
    recent = period(Date.new(2026, 10, 5), Date.new(2026, 11, 1)).tap(&:save!)
    current = period(Date.new(2026, 12, 1)).tap(&:save!)

    expect(described_class.latest_first).to eq([current, recent, old])
  end

  it 'renews the group when a period changes, so the cached reports expire' do
    saved = period.tap(&:save!)

    travel_to(1.hour.from_now) do
      expect { saved.update!(ended_on: Date.current) }.to(change { truck_group.reload.updated_at })
    end
  end
end
