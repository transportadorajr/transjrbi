require 'rails_helper'

RSpec.describe VehicleComponentChanges::BackfillCommand do
  let(:tenant) { create(:tenant) }

  before do
    %w[AYY2I14 TBR2J02 ALC6D72 AJR4391].each { |plate| create(:atua_vehicle, tenant:, plate:) }
  end

  it 'registers the oil changes of the maintenance spreadsheet for the own tractors of the tenant' do
    result = described_class.call(tenant)

    expect(result).to have_attributes(created: 4, updated: 0)
    expect(tenant.vehicle_component_changes.order(:plate).pluck(:plate, :component_type, :changed_on, :odometer_km, :interval_km)).to eq([
      ['AJR4391', 'oil', Date.new(2026, 12, 2), 104_101, 30_000],
      ['ALC6D72', 'oil', Date.new(2026, 10, 26), 693_687, 30_000],
      ['AYY2I14', 'oil', Date.new(2026, 2, 13), 1_187_283, 30_000],
      ['TBR2J02', 'oil', Date.new(2026, 11, 23), 283_000, 60_000],
    ])
  end

  context 'when the tenant has none of the tractors of the spreadsheet' do
    let!(:other_tenant) { create(:tenant) }

    it 'registers nothing' do
      expect { described_class.call(other_tenant) }.not_to change(VehicleComponentChange, :count)
    end
  end
end
