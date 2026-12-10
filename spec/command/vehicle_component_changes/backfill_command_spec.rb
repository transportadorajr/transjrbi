require 'rails_helper'

RSpec.describe VehicleComponentChanges::BackfillCommand do
  let(:tenant) { create(:tenant) }

  before do
    %w[AYY2I14 TBR2J02 ALC6D72 AJR4391].each { |plate| create(:atua_vehicle, tenant:, plate:) }
  end

  it 'registers the oil changes of the maintenance spreadsheet for the own tractors of the tenant' do
    result = described_class.call(tenant)

    expect(result).to have_attributes(created: 5, updated: 0)
    expect(tenant.vehicle_component_changes.order(:plate, :changed_on).pluck(:plate, :component_type, :changed_on, :odometer_km, :interval_km)).to eq([
      ['AJR4391', 'oil', Date.new(2026, 12, 2), 104_101, 30_000],
      ['ALC6D72', 'oil', Date.new(2026, 10, 26), 693_687, 30_000],
      ['AYY2I14', 'oil', Date.new(2026, 2, 13), 1_187_283, 30_000],
      ['AYY2I14', 'oil', Date.new(2026, 12, 9), 1_253_760, 30_000],
      ['TBR2J02', 'oil', Date.new(2026, 11, 23), 283_000, 60_000],
    ])
  end

  it 'keeps the latest oil change of a tractor as its current one' do
    described_class.call(tenant)

    expect(tenant.vehicle_component_changes.latest.find_by(plate: 'AYY2I14')).to have_attributes(
      changed_on: Date.new(2026, 12, 9), odometer_km: 1_253_760, next_change_km: 1_283_760,
    )
  end

  context 'when the backfill already ran with the previous spreadsheet' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'AYY2I14', component_type: :oil, changed_on: Date.new(2026, 2, 13), odometer_km: 1_187_283, interval_km: 30_000)
    end

    it 'adds only the oil changes that are not registered yet' do
      expect { described_class.call(tenant) }.to change(VehicleComponentChange, :count).by(4)
      expect(tenant.vehicle_component_changes.where(plate: 'AYY2I14').order(:changed_on).pluck(:changed_on)).to eq([Date.new(2026, 2, 13), Date.new(2026, 12, 9)])
    end
  end

  context 'when the tenant has none of the tractors of the spreadsheet' do
    let!(:other_tenant) { create(:tenant) }

    it 'registers nothing' do
      expect { described_class.call(other_tenant) }.not_to change(VehicleComponentChange, :count)
    end
  end
end
