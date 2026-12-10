require 'rails_helper'
require Rails.root.join('db/migrate/20261210151726_backfill_december_oil_changes')

RSpec.describe BackfillDecemberOilChanges do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'with a tenant whose tractor already has the oil change of the first backfill' do
    let!(:tenant) { create(:tenant) }

    before do
      create(:atua_vehicle, tenant:, plate: 'RHL2G11')
      create(:vehicle_component_change, tenant:, plate: 'RHL2G11', component_type: :oil, changed_on: Date.new(2026, 9, 16), odometer_km: 1_000_439, interval_km: 40_000)
    end

    it 'registers the December oil change and keeps it as the latest one' do
      expect { migration.up }.to change(VehicleComponentChange, :count).by(1)

      expect(tenant.vehicle_component_changes.order(:changed_on).pluck(:changed_on, :odometer_km, :interval_km)).to eq([
        [Date.new(2026, 9, 16), 1_000_439, 40_000],
        [Date.new(2026, 12, 7), 1_043_879, 40_000],
      ])
      expect(tenant.vehicle_component_changes.latest.sole.next_change_km).to eq(1_083_879)
    end

    it 'can run again without changing anything' do
      migration.up

      expect { migration.up }.not_to change(VehicleComponentChange, :count)
    end
  end
end
