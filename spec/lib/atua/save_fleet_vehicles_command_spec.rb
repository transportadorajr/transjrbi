require 'rails_helper'

RSpec.describe Atua::SaveFleetVehiclesCommand do
  let(:tenant) { create(:tenant) }
  let(:import) { create(:atua_import, tenant:, report_type: 'fleet_vehicles', status_type: 'running') }
  let(:spreadsheet) { read_atua_fixture(:fleet_vehicles) }

  context 'when the tractors of the report are registered' do
    let!(:tractor) { create(:atua_vehicle, tenant:, code: 812, plate: 'RHJ4E07') }
    let!(:sold) { create(:atua_vehicle, tenant:, code: 815, plate: 'QPB3A90') }
    let!(:without_odometer) { create(:atua_vehicle, tenant:, code: 820, plate: 'BCN1A44', odometer_km: 700_000, odometer_updated_at: Time.zone.local(2026, 11, 1)) }
    let!(:trailer) { create(:atua_vehicle, tenant:, code: 830, plate: 'ABC1D23', category: 'Carreta') }
    let!(:other_tenant_tractor) { create(:atua_vehicle, tenant: create(:tenant, name: 'Outra Ltda', trade_name: 'Outra'), code: 812, plate: 'RHJ4E07') }

    it 'updates the odometer of the tractors only' do
      freeze_time do
        result = nil

        expect { result = described_class.call(import, spreadsheet) }.not_to change(Atua::Vehicle, :count)

        expect(result).to have_attributes(inserted: 0, updated: 2, removed: 0, warning: nil)
        expect(tractor.reload).to have_attributes(odometer_km: 462_345, odometer_updated_at: Time.current)
        expect(sold.reload).to have_attributes(odometer_km: 1, odometer_updated_at: Time.current)
        expect(without_odometer.reload).to have_attributes(odometer_km: 700_000, odometer_updated_at: Time.zone.local(2026, 11, 1))
        expect(trailer.reload).to have_attributes(odometer_km: nil, odometer_updated_at: nil)
        expect(other_tenant_tractor.reload).to have_attributes(odometer_km: nil, odometer_updated_at: nil)
      end
    end

    it 'keeps the data and the import of the vehicles report' do
      previous_import = tractor.atua_import_id

      described_class.call(import, spreadsheet)

      expect(tractor.reload).to have_attributes(atua_import_id: previous_import, removed_from_atua_at: nil, category: 'Caminhão / Cavalo')
    end

    it 'gives the same result when it runs again' do
      described_class.call(import, spreadsheet)

      expect(described_class.call(import, spreadsheet).updated).to eq(2)
      expect(tractor.reload.odometer_km).to eq(462_345)
    end
  end

  context 'when a tractor was removed from the Atua' do
    let!(:removed) { create(:atua_vehicle, tenant:, code: 812, plate: 'RHJ4E07', removed_from_atua_at: 1.day.ago) }

    it 'does not update it' do
      expect(described_class.call(import, spreadsheet).updated).to eq(0)
      expect(removed.reload.odometer_km).to be_nil
    end
  end

  context 'when no vehicle of the report is registered' do
    let!(:unrelated) { create(:atua_vehicle, tenant:, code: 999, plate: 'XYZ9A99') }

    it 'creates no vehicle and removes nothing' do
      expect(described_class.call(import, spreadsheet)).to have_attributes(inserted: 0, updated: 0, removed: 0)
      expect(tenant.atua_vehicles.active).to eq([unrelated])
    end
  end

  it 'is the save command of the fleet vehicles report' do
    expect(Atua::SaveReportCommand.for(:fleet_vehicles)).to eq(described_class)
  end
end
