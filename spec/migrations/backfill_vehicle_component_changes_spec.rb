require 'rails_helper'
require Rails.root.join('db/migrate/20261202190841_backfill_vehicle_component_changes')

RSpec.describe BackfillVehicleComponentChanges do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }

  before do
    create(:atua_vehicle, tenant:, plate: 'TBR2J02')
    create(:atua_vehicle, tenant: other_tenant, plate: 'RHJ4E07')
  end

  it 'registers the oil changes of the spreadsheet on the tenant that owns each tractor' do
    expect { migration.up }.to change(VehicleComponentChange, :count).by(2)

    expect(tenant.vehicle_component_changes.pluck(:plate, :odometer_km, :interval_km)).to eq([['TBR2J02', 283_000, 60_000]])
    expect(other_tenant.vehicle_component_changes.pluck(:plate, :odometer_km, :interval_km)).to eq([['RHJ4E07', 462_512, 40_000]])
  end

  it 'can run again without changing anything' do
    migration.up

    expect { migration.up }.not_to change(VehicleComponentChange, :count)
  end
end
