require 'rails_helper'

RSpec.describe Vehicles::CurrentOdometerCommand do
  let(:tenant) { create(:tenant) }

  def create_trip(on:, km:, plate: 'RHJ4E07', empty_km: nil, **attributes)
    manifest = create(:atua_manifest, :with_transport_document, tenant:, plate:, issued_on: on, departure_on: on, **attributes)
    manifest.documents.update_all(calculated_distance_km: km)
    create(:empty_leg, tenant:, plate:, next_manifest_code: manifest.code, distance_km: empty_km) if empty_km
    manifest
  end

  context 'when the plate has a change and trips after it' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 10), odometer_km: 460_000)
      create_trip(on: Date.new(2026, 11, 9), km: 900)
      create_trip(on: Date.new(2026, 11, 10), km: 800)
      create_trip(on: Date.new(2026, 11, 12), km: 1_200, empty_km: BigDecimal('300.4'))
      create_trip(on: Date.new(2026, 11, 20), km: 1_000)
      create_trip(on: Date.new(2026, 11, 21), km: 5_000, status: 'Cancelado')
    end

    it 'adds the loaded and empty kilometers of the trips after the reading' do
      odometer = described_class.call(tenant, %w[RHJ4E07]).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 460_000, read_on: Date.new(2026, 11, 10), driven_km: 2_500, current_km: 462_500, source: :calculated)
    end
  end

  context 'when a maintenance order has a newer odometer than the change' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 1), odometer_km: 450_000)
      create(:maintenance_order, tenant:, number: 1, plate: 'RHJ4E07', opened_at: Time.zone.local(2026, 11, 15, 8), odometer_km: 456_000)
      create(:maintenance_order, tenant:, number: 2, plate: 'RHJ4E07', opened_at: Time.zone.local(2026, 11, 18, 8), odometer_km: 999_000,
                                 status_type: 'cancelled')
      create_trip(on: Date.new(2026, 11, 10), km: 1_000)
      create_trip(on: Date.new(2026, 11, 16), km: 700)
    end

    it 'starts from the odometer of the order' do
      odometer = described_class.call(tenant, %w[RHJ4E07]).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 456_000, read_on: Date.new(2026, 11, 15), driven_km: 700, current_km: 456_700, source: :calculated)
    end
  end

  context 'when the Atua has the odometer of the plate' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 10), odometer_km: 460_000)
      create_trip(on: Date.new(2026, 11, 12), km: 3_000)
      create(:atua_vehicle, tenant:, plate: 'RHJ4E07', odometer_km: 461_500, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
    end

    it 'uses the Atua odometer instead of the trips' do
      odometer = described_class.call(tenant, %w[RHJ4E07]).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 461_500, read_on: Date.new(2026, 12, 3), driven_km: 0, current_km: 461_500, source: :atua)
    end
  end

  context 'when the Atua odometer is behind the last registered reading' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 10), odometer_km: 460_000)
      create_trip(on: Date.new(2026, 11, 12), km: 1_000)
      create(:atua_vehicle, tenant:, plate: 'RHJ4E07', odometer_km: 430_000, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
    end

    it 'still uses the Atua odometer' do
      odometer = described_class.call(tenant, %w[RHJ4E07]).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 430_000, read_on: Date.new(2026, 12, 3), driven_km: 0, current_km: 430_000, source: :atua)
    end
  end

  context 'when the plate has only the Atua odometer' do
    before do
      create(:atua_vehicle, tenant:, plate: 'RHJ4E07', odometer_km: 465_000, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
      create(:atua_vehicle, tenant:, plate: 'QPB3A90', odometer_km: 0, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
      create(:atua_vehicle, tenant:, plate: 'BCN1A44', odometer_km: 300_000, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30),
                            removed_from_atua_at: Time.zone.local(2026, 12, 3, 5, 30))
    end

    it 'uses it and ignores the zero and the removed vehicles' do
      odometers = described_class.call(tenant, %w[RHJ4E07 QPB3A90 BCN1A44])

      expect(odometers.keys).to eq(%w[RHJ4E07])
      expect(odometers['RHJ4E07']).to have_attributes(reading_km: 465_000, read_on: Date.new(2026, 12, 3), current_km: 465_000, source: :atua)
    end
  end

  context 'when a change has an estimated odometer to be reviewed' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 1), odometer_km: 450_000)
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :battery, changed_on: Date.new(2026, 11, 15), odometer_km: 999_000,
                                        odometer_review_at: Time.current)
    end

    it 'does not use it as a reading' do
      odometer = described_class.call(tenant, %w[RHJ4E07]).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 450_000, read_on: Date.new(2026, 11, 1))
    end
  end

  context 'when the odometer is asked on a past day' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 1), odometer_km: 450_000)
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 20), odometer_km: 456_000)
      create_trip(on: Date.new(2026, 11, 5), km: 1_000)
      create_trip(on: Date.new(2026, 11, 12), km: 900)
      create(:atua_vehicle, tenant:, plate: 'RHJ4E07', odometer_km: 461_500, odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
    end

    it 'uses only the readings and trips up to that day' do
      odometer = described_class.call(tenant, %w[RHJ4E07], on: Date.new(2026, 11, 10)).fetch('RHJ4E07')

      expect(odometer).to have_attributes(reading_km: 450_000, read_on: Date.new(2026, 11, 1), driven_km: 1_000, current_km: 451_000, source: :calculated)
    end
  end

  context 'when the plate has no reading' do
    before { create_trip(on: Date.new(2026, 11, 16), km: 700) }

    it 'has no odometer' do
      expect(described_class.call(tenant, %w[RHJ4E07])).to eq({})
    end
  end

  context 'when another tenant has a reading of the same plate' do
    before { create(:vehicle_component_change, tenant: create(:tenant, name: 'Outra Ltda', trade_name: 'Outra'), plate: 'RHJ4E07') }

    it 'ignores it' do
      expect(described_class.call(tenant, %w[RHJ4E07])).to eq({})
    end
  end
end
