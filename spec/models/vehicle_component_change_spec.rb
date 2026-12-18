require 'rails_helper'

RSpec.describe VehicleComponentChange do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'requires the plate, the change date, the odometer and the interval' do
      change = described_class.new(tenant:, component_type: :oil)

      expect(change).not_to be_valid
      expect(change.errors.attribute_names).to contain_exactly(:plate, :changed_on, :odometer_km, :interval_km)
    end

    it 'rejects an unknown component' do
      change = build(:vehicle_component_change, tenant:, component_type: 'tire')

      expect(change).not_to be_valid
      expect(change.errors.attribute_names).to eq([:component_type])
    end
  end

  describe '#next_change_km' do
    it 'adds the interval to the odometer of the change' do
      expect(build(:vehicle_component_change, odometer_km: 462_512, interval_km: 40_000).next_change_km).to eq(502_512)
    end
  end

  describe '.latest' do
    let!(:old_oil) { create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 5, 1), odometer_km: 420_000) }
    let!(:new_oil) { create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 1), odometer_km: 460_000) }
    let!(:battery) { create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :battery, changed_on: Date.new(2026, 3, 1)) }
    let!(:other_plate) { create(:vehicle_component_change, tenant:, plate: 'SED8I79', changed_on: Date.new(2026, 1, 1)) }

    it 'keeps only the last change of each plate and component' do
      expect(described_class.latest).to contain_exactly(new_oil, battery, other_plate)
    end
  end

  describe '.by_source' do
    let!(:manual) { create(:vehicle_component_change, tenant:) }
    let!(:from_atua) { create(:vehicle_component_change, tenant:, atua_expense: create(:atua_expense, tenant:, history_code: 512)) }

    it 'separates the changes of the Atua expenses from the ones registered by hand' do
      expect(described_class.by_source('atua')).to eq([from_atua])
      expect(described_class.by_source('manual')).to eq([manual])
      expect(described_class.by_source('other')).to contain_exactly(manual, from_atua)
    end
  end

  describe '#cost' do
    it 'is the total of the Atua expense of the change' do
      expense = build(:atua_expense, total_cents: 485_717)

      expect(build(:vehicle_component_change, atua_expense: expense).cost).to eq(Money.from_cents(485_717))
      expect(build(:vehicle_component_change).cost).to be_nil
    end
  end

  describe '#km_alert?' do
    it 'alerts by km only when the change has an interval' do
      expect(build(:vehicle_component_change, interval_km: 40_000)).to be_km_alert
      expect(build(:vehicle_component_change, interval_km: 0)).not_to be_km_alert
    end
  end

  describe '.components_for' do
    it 'adds the arla filter only for Mercedes-Benz vehicles' do
      mercedes = build(:atua_vehicle, brand: 'MERCEDES-BENZ')
      scania = build(:atua_vehicle, brand: 'SCANIA')

      expect(described_class.components_for(mercedes)).to eq(%i[oil battery arla_filter])
      expect(described_class.components_for(scania)).to eq(%i[oil battery])
    end
  end

  describe 'export columns' do
    it 'translates every exported column' do
      expect(described_class.export_columns).to all(be_translated)
    end
  end
end
