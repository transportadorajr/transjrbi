require 'rails_helper'

RSpec.describe TruckGroupPlateForm do
  it 'normalizes the plate and builds the period' do
    form = described_class.new(plate: 'bav-5a04', started_on: '2026-11-01', ended_on: '2026-11-20')

    travel_to(Date.new(2026, 12, 1)) { expect(form).to be_valid }
    expect(form.plate_period).to have_attributes(plate: 'BAV5A04', started_on: Date.new(2026, 11, 1), ended_on: Date.new(2026, 11, 20))
  end

  it 'loads a stored period' do
    period = create(:truck_group_plate, started_on: Date.new(2026, 11, 1))

    expect(described_class.for_plate_period(period)).to have_attributes(id: period.id, plate: 'BAV5A04', started_on: Date.new(2026, 11, 1), ended_on: nil)
  end

  it 'rejects a blank plate and future dates' do
    form = described_class.new(plate: '', started_on: Date.tomorrow, ended_on: Date.tomorrow)

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to contain_exactly(
      'Placa não pode ficar em branco', 'Desde não pode ser uma data futura', 'Até não pode ser uma data futura'
    )
  end
end
