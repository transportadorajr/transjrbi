require 'rails_helper'

RSpec.describe VehicleComponentChanges::ImportCommand do
  let(:tenant) { create(:tenant) }
  let(:rows) do
    [
      { plate: 'RHJ4E07', odometer_km: 462_512, changed_on: '23/11/2026', next_change_km: 502_512 },
      { plate: "BCN1A44\t", odometer_km: 1_275_731, changed_on: Date.new(2026, 11, 4), next_change_km: 1_335_731 },
      { plate: 'TBR4J04', odometer_km: 238_000, changed_on: '10/08/2026', next_change_km: '' },
      { plate: 'IBA9C46', odometer_km: '', changed_on: '', next_change_km: 40_000 },
    ]
  end

  before do
    %w[RHJ4E07 BCN1A44 TBR4J04 IBA9C46].each { |plate| create(:atua_vehicle, tenant:, plate:) }
  end

  it 'registers the oil changes with the interval up to the next change' do
    result = nil

    expect { result = described_class.call(tenant, rows) }.to change(VehicleComponentChange, :count).by(3)

    expect(result).to have_attributes(created: 3, updated: 0, skipped: 1)
    expect(tenant.vehicle_component_changes.order(:plate).pluck(:plate, :component_type, :changed_on, :odometer_km, :interval_km)).to eq([
      ['BCN1A44', 'oil', Date.new(2026, 11, 4), 1_275_731, 60_000],
      ['RHJ4E07', 'oil', Date.new(2026, 11, 23), 462_512, 40_000],
      ['TBR4J04', 'oil', Date.new(2026, 8, 10), 238_000, 40_000],
    ])
  end

  it 'does not duplicate the changes when it runs again' do
    described_class.call(tenant, rows)
    result = nil

    expect { result = described_class.call(tenant, rows) }.not_to change(VehicleComponentChange, :count)
    expect(result).to have_attributes(created: 0, updated: 0, skipped: 4)
  end

  context 'when the rows bring another next change for a change already registered' do
    let(:updated_rows) do
      [
        { plate: 'RHJ4E07', odometer_km: 462_512, changed_on: '23/11/2026', next_change_km: 492_512 },
        { plate: 'AJR4391', odometer_km: 104_101, changed_on: '02/12/2026', next_change_km: 134_101 },
      ]
    end

    before do
      create(:atua_vehicle, tenant:, plate: 'AJR4391')
      described_class.call(tenant, rows)
    end

    it 'updates the interval of the change already registered and registers the new ones' do
      result = nil

      expect { result = described_class.call(tenant, updated_rows) }.to change(VehicleComponentChange, :count).by(1)

      expect(result).to have_attributes(created: 1, updated: 1, skipped: 0)
      expect(tenant.vehicle_component_changes.where(plate: %w[RHJ4E07 AJR4391]).order(:plate)
        .pluck(:plate, :changed_on, :odometer_km, :interval_km)).to eq([
          ['AJR4391', Date.new(2026, 12, 2), 104_101, 30_000],
          ['RHJ4E07', Date.new(2026, 11, 23), 462_512, 30_000],
        ])
    end
  end

  context 'when a row lists a tractor by its plate before the Mercosul conversion' do
    let(:old_plate_rows) { [{ plate: 'ALC6372', odometer_km: 693_687, changed_on: '26/10/2026', next_change_km: 723_687 }] }

    before { create(:atua_vehicle, tenant:, plate: 'ALC6D72') }

    it 'registers the change on the Mercosul plate of the tractor' do
      described_class.call(tenant, old_plate_rows)

      expect(tenant.vehicle_component_changes.pluck(:plate, :odometer_km, :interval_km)).to eq([['ALC6D72', 693_687, 30_000]])
    end
  end

  context 'when a plate is not an own tractor of the tenant' do
    let(:other_rows) do
      [
        { plate: 'QWE1A23', odometer_km: 100_000, changed_on: '01/10/2026', next_change_km: 140_000 },
        { plate: 'CAR1A11', odometer_km: 200_000, changed_on: '01/10/2026', next_change_km: 240_000 },
      ]
    end

    before do
      create(:atua_vehicle, plate: 'QWE1A23')
      create(:atua_vehicle, tenant:, plate: 'CAR1A11', category: Atua::Vehicle::TRAILER_CATEGORY)
    end

    it 'skips the row without registering a change' do
      result = nil

      expect { result = described_class.call(tenant, other_rows) }.not_to change(VehicleComponentChange, :count)
      expect(result).to have_attributes(created: 0, updated: 0, skipped: 2)
    end
  end
end
