require 'rails_helper'

RSpec.describe VehicleStopForm do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:truck) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }
  let(:attributes) do
    { plate: 'RHJ4E07', kind_type: 'loading', customer_name: ' USIMINAS  IPATINGA ', arrived_at: '2026-12-13T08:00', left_at: '2026-12-13T11:20' }
  end

  def form(**changes)
    described_class.new(tenant:, user:, **attributes, **changes)
  end

  it 'stores a manual stop with its author' do
    expect { form.save }.to change(VehicleStop, :count).by(1)

    expect(VehicleStop.last).to have_attributes(
      tenant:, plate: 'RHJ4E07', kind_type: 'loading', customer_name: 'USIMINAS IPATINGA', arrived_at: Time.zone.local(2026, 12, 13, 8),
      left_at: Time.zone.local(2026, 12, 13, 11, 20), last_seen_at: Time.zone.local(2026, 12, 13, 11, 20), source_type: 'manual',
      adjusted_by: user, adjusted_at: Time.current
    )
  end

  it 'adjusts a tracked stop, keeping where it came from' do
    stop = create(:vehicle_stop, :classified, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 9), left_at: Time.zone.local(2026, 12, 13, 10))
    adjustment = described_class.for_vehicle_stop(stop, user:)
    adjustment.assign_attributes(left_at: '2026-12-13T12:00')

    expect(adjustment.save).to be(true)
    expect(stop.reload).to have_attributes(left_at: Time.zone.local(2026, 12, 13, 12), source_type: 'tracker', adjusted_by: user, city: 'Ipatinga')
  end

  it 'requires every field' do
    blank = described_class.new(tenant:, user:)

    expect(blank.save).to be_falsey
    expect(blank.errors.attribute_names).to match_array(described_class::STOP_ATTRIBUTES)
  end

  it 'refuses a truck out of the fleet, an unknown kind and inconsistent times' do
    expect(form(plate: 'ZZZ9Z99').tap(&:valid?).errors.attribute_names).to eq([:plate])
    expect(form(kind_type: 'x').tap(&:valid?).errors.attribute_names).to eq([:kind_type])
    expect(form(left_at: '2026-12-13T08:00').tap(&:valid?).errors[:left_at]).to eq(['deve ser posterior à chegada'])
    expect(form(left_at: '2026-12-14T09:01').tap(&:valid?).errors[:left_at]).to eq(['não pode ser no futuro'])
  end

  it 'refuses a time already taken by another stop of the truck shown on the screen' do
    create(:vehicle_stop, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 9), left_at: Time.zone.local(2026, 12, 13, 10))
    expect(form).to be_valid

    create(:vehicle_stop, :classified, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 9), left_at: Time.zone.local(2026, 12, 13, 10))
    expect(form.tap(&:valid?).errors[:arrived_at]).to eq(['coincide com outra parada deste caminhão: USIMINAS, chegada em 13/12/2026 09:00'])
  end
end
