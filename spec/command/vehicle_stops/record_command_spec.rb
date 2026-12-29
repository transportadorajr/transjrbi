require 'rails_helper'

RSpec.describe VehicleStops::RecordCommand do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:truck) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }
  let!(:position) { create(:vehicle_position, tenant:, plate: 'RHJ4E07', latitude: -19.47, longitude: -42.53, address: 'Rua A, Ipatinga - MG') }

  def move(time, **attributes)
    position.update!(recorded_at: time, **attributes)
    described_class.call(tenant)
  end

  it 'opens a stop where the truck is and extends it while it stays within 500 meters' do
    described_class.call(tenant)
    move(45.minutes.from_now, latitude: -19.473)

    expect(VehicleStop.sole).to have_attributes(
      tenant:, plate: 'RHJ4E07', arrived_at: Time.current, last_seen_at: 45.minutes.from_now, left_at: nil, latitude: -19.47, longitude: -42.53,
      address: 'Rua A, Ipatinga - MG', kind_type: nil, source_type: 'tracker'
    )
  end

  it 'changes nothing when the same position is recorded again' do
    described_class.call(tenant)

    expect { described_class.call(tenant) }.not_to(change { VehicleStop.sole.attributes })
  end

  it 'finishes the stop at the last signal in the place when the truck leaves' do
    described_class.call(tenant)
    move(45.minutes.from_now)
    move(60.minutes.from_now, latitude: -19.6)

    expect(VehicleStop.order(:arrived_at).pluck(:arrived_at, :left_at)).to eq([[Time.current, 45.minutes.from_now], [60.minutes.from_now, nil]])
  end

  it 'forgets a stop shorter than 30 minutes' do
    described_class.call(tenant)
    move(15.minutes.from_now, latitude: -19.6)

    expect(VehicleStop.sole).to have_attributes(arrived_at: 15.minutes.from_now, latitude: -19.6)
  end

  it 'does not count a long time without signal as part of the stop' do
    described_class.call(tenant)
    move(1.hour.from_now)
    move(14.hours.from_now)

    expect(VehicleStop.order(:arrived_at).pluck(:arrived_at, :left_at)).to eq([[Time.current, 1.hour.from_now], [14.hours.from_now, nil]])
  end

  it 'finishes the stop and opens no other when the truck arrives at the base' do
    described_class.call(tenant)
    move(1.hour.from_now)
    move(2.hours.from_now, reference: 'em Base Transportadora Jr, Cascavel, Pr')

    expect(VehicleStop.sole.left_at).to eq(1.hour.from_now)
  end

  it 'ignores third parties, other tenants and positions without coordinates' do
    position.update!(latitude: nil)
    create(:atua_vehicle, tenant:, plate: 'TER1A11', ownership: 'Terceiro')
    create(:vehicle_position, tenant:, plate: 'TER1A11', latitude: -19.47, longitude: -42.53)
    create(:vehicle_position, plate: 'RHJ4E07', latitude: -19.47, longitude: -42.53)

    expect { described_class.call(tenant) }.not_to change(VehicleStop, :count)
  end
end
