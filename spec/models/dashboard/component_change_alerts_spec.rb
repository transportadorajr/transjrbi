require 'rails_helper'

RSpec.describe Dashboard::ComponentChangeAlerts do
  let(:tenant) { create(:tenant) }
  let!(:scania) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA') }
  let!(:mercedes) { create(:atua_vehicle, tenant:, plate: 'TBR2J02', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'MERCEDES-BENZ') }
  let(:vehicles) { tenant.atua_vehicles.own_tractors }

  def summary(rows)
    rows.map { |row| [row.plate, row.component_type, row.current_km, row.remaining_km, row.band] }
  end

  before do
    create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :oil, changed_on: Date.new(2026, 11, 1), odometer_km: 460_000,
                                      interval_km: 40_000)
    create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :battery, changed_on: Date.new(2026, 1, 1),
                                      odometer_km: 400_000, interval_km: 65_000)
    create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :oil, changed_on: Date.new(2026, 11, 1), odometer_km: 283_000,
                                      interval_km: 60_000)
    create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :arla_filter, changed_on: Date.new(2026, 6, 1),
                                      odometer_km: 225_000, interval_km: 54_000)
    create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :battery, changed_on: Date.new(2026, 2, 1),
                                      odometer_km: 200_000, interval_km: 83_000)
  end

  describe '#rows' do
    it 'does not alert a change without an interval' do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :battery, changed_on: Date.new(2026, 11, 20),
                                        odometer_km: 460_500, interval_km: 0)

      alerts = described_class.new(tenant:, vehicles:, component_type: 'battery')

      expect(summary(alerts.rows)).to include(['RHJ4E07', :battery, 460_500, nil, :unregistered])
    end

    it 'lists every component of the tractors from the closest change to the furthest, with the unregistered ones last' do
      alerts = described_class.new(tenant:, vehicles:)

      expect(summary(alerts.rows)).to eq([
                                           ['TBR2J02', :arla_filter, 283_000, -4_000, :critical],
                                           ['TBR2J02', :battery, 283_000, 0, :critical],
                                           ['RHJ4E07', :battery, 460_000, 5_000, :attention],
                                           ['RHJ4E07', :oil, 460_000, 40_000, :ok],
                                           ['TBR2J02', :oil, 283_000, 60_000, :ok],
                                         ])
    end

    it 'keeps only the component filtered' do
      alerts = described_class.new(tenant:, vehicles:, component_type: 'arla_filter')

      expect(summary(alerts.rows)).to eq([['TBR2J02', :arla_filter, 283_000, -4_000, :critical]])
    end
  end

  describe 'bands' do
    before do
      create(:atua_vehicle, tenant:, plate: 'SED8I79', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA')
      create(:atua_vehicle, tenant:, plate: 'BDX6F67', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA')
      create(:vehicle_component_change, tenant:, plate: 'SED8I79', component_type: :oil, changed_on: Date.new(2026, 11, 1), odometer_km: 590_000,
                                        interval_km: 1_000)
      create(:vehicle_component_change, tenant:, plate: 'SED8I79', component_type: :battery, changed_on: Date.new(2026, 11, 1),
                                        odometer_km: 590_000, interval_km: 5_001)
    end

    it 'counts the rows of each band and filters them' do
      alerts = described_class.new(tenant:, vehicles:)

      expect(alerts.counts).to eq(ok: 3, attention: 2, critical: 2, unregistered: 2)
      expect(summary(alerts.with_band('attention'))).to eq([['SED8I79', :oil, 590_000, 1_000, :attention],
                                                            ['RHJ4E07', :battery, 460_000, 5_000, :attention]])
      expect(summary(alerts.with_band('unregistered'))).to eq([['BDX6F67', :battery, nil, nil, :unregistered],
                                                               ['BDX6F67', :oil, nil, nil, :unregistered]])
      expect(alerts.with_band('unknown')).to eq(alerts.rows)
    end
  end
end
