require 'rails_helper'

RSpec.describe VehicleStop do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }

  def create_stop(**attributes)
    create(:vehicle_stop, :classified, tenant:, **attributes)
  end

  it 'requires the plate and a departure after the arrival' do
    stop = build(:vehicle_stop, tenant:, plate: nil, left_at: 7.hours.ago)

    expect(stop).not_to be_valid
    expect(stop.errors.attribute_names).to contain_exactly(:plate, :left_at)
  end

  it 'does not accept an adjustment of a user of another tenant' do
    expect(build(:vehicle_stop, tenant:, adjusted_by: create(:user))).not_to be_valid
  end

  it 'keeps only one ongoing stop for each truck' do
    create_stop(left_at: nil)

    expect { create_stop(left_at: nil) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'measures an ongoing stop until the last signal' do
    ongoing = create_stop(left_at: nil, last_seen_at: 1.hour.ago)

    expect(ongoing).to have_attributes(ongoing?: true, ended_at: 1.hour.ago, duration: 5.hours.to_i)
    expect(create_stop(plate: 'BBB1B01').duration).to eq(4.hours.to_i)
  end

  it 'separates the stops adjusted by hand from the tracked ones' do
    adjusted = create_stop(adjusted_at: Time.current)
    tracked = create_stop(plate: 'BBB1B01')

    expect([adjusted, tracked].map(&:adjusted?)).to eq([true, false])
    expect(tenant.vehicle_stops.adjusted).to eq([adjusted])
    expect(tenant.vehicle_stops.not_adjusted).to eq([tracked])
  end

  it 'filters by period, customer, plate and kind' do
    old = create_stop(arrived_at: Time.zone.local(2026, 12, 1, 8), left_at: Time.zone.local(2026, 12, 1, 10), customer_name: 'GERDAU')
    recent = create_stop(plate: 'BBB1B01', kind_type: 'unloading')

    expect(described_class.arrived_from('2026-12-02')).to eq([recent])
    expect(described_class.arrived_until('2026-12-01')).to eq([old])
    expect(described_class.arrived_from('x').arrived_until('')).to contain_exactly(old, recent)
    expect(described_class.by_customer_name('gerd')).to eq([old])
    expect(described_class.by_plate('bbb-1b01')).to eq([recent])
    expect(described_class.by_kind('unloading')).to eq([recent])
    expect(described_class.by_kind('x').count).to eq(2)
  end

  it 'finds the stops that overlap a period' do
    stop = create_stop

    expect(described_class.overlapping(3.hours.ago, 1.hour.ago)).to eq([stop])
    expect(described_class.overlapping(2.hours.ago, 1.hour.ago)).to eq([])
  end

  it 'averages only the finished stops of each kind' do
    create_stop
    create_stop(plate: 'BBB1B01', arrived_at: 4.hours.ago)
    create_stop(plate: 'CCC1C01', arrived_at: 60.hours.ago, left_at: nil)
    create(:vehicle_stop, tenant:, plate: 'DDD1D01')

    expect(described_class.average_durations).to eq(loading: 3.hours.to_i, unloading: nil)
  end

  it 'has a translated header for every exported column' do
    columns = described_class.export_columns.reject { |column| described_class::EXPORT_EXCEPTIONS.include?(column.name) }

    expect(columns.map(&:name)).to match_array(%w[plate arrived_at left_at kind_type precision_type customer_name city state adjusted_at duration_hours adjusted_by])
    expect(columns).to all(be_translated)
  end
end
