require 'rails_helper'

RSpec.describe VehicleComponentChangeForm do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant:) }
  let!(:scania) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA') }
  let!(:mercedes) { create(:atua_vehicle, tenant:, plate: 'TBR2J02', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'MERCEDES-BENZ') }

  before { travel_to(Time.zone.local(2026, 12, 2, 10)) }

  describe '#save' do
    it 'registers the change of an own tractor' do
      form = described_class.new(tenant:, created_by: user, plate: 'rhj-4e07', component_type: 'oil', changed_on: Date.new(2026, 11, 23),
                                 odometer_km: '462512', interval_km: '40000', notes: ' Troca em Uberaba ')

      expect { expect(form.save).to be(true) }.to change(VehicleComponentChange, :count).by(1)

      expect(VehicleComponentChange.last).to have_attributes(tenant:, created_by: user, plate: 'RHJ4E07', component_type: 'oil',
                                                             changed_on: Date.new(2026, 11, 23), odometer_km: 462_512, interval_km: 40_000,
                                                             notes: 'Troca em Uberaba')
    end

    it 'uses the default interval of the oil when it is blank' do
      form = described_class.new(tenant:, plate: 'RHJ4E07', component_type: 'oil', changed_on: Date.new(2026, 11, 23), odometer_km: 462_512)

      expect(form.save).to be(true)
      expect(VehicleComponentChange.last.interval_km).to eq(40_000)
    end

    context 'when the plate already has a change of the item' do
      before do
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :oil, changed_on: Date.new(2026, 1, 10), interval_km: 50_000)
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :oil, changed_on: Date.new(2026, 8, 10), interval_km: 60_000)
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :battery, changed_on: Date.new(2026, 9, 1),
                                          interval_km: 80_000)
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :oil, changed_on: Date.new(2026, 10, 1), interval_km: 30_000)
      end

      it 'repeats the interval of the last change of the item on the plate when it is blank' do
        form = described_class.new(tenant:, plate: 'TBR2J02', component_type: 'oil', changed_on: Date.new(2026, 11, 23), odometer_km: 343_000)

        expect(form.suggested_interval_km).to eq(60_000)
        expect { expect(form.save).to be(true) }.to change(VehicleComponentChange, :count).by(1)
        expect(VehicleComponentChange.last.interval_km).to eq(60_000)
      end

      it 'keeps the interval typed by the user' do
        form = described_class.new(tenant:, plate: 'TBR2J02', component_type: 'oil', changed_on: Date.new(2026, 11, 23), odometer_km: 343_000,
                                   interval_km: 40_000)

        expect(form.save).to be(true)
        expect(VehicleComponentChange.last.interval_km).to eq(40_000)
      end
    end

    it 'requires the interval of the battery' do
      form = described_class.new(tenant:, plate: 'RHJ4E07', component_type: 'battery', changed_on: Date.new(2026, 11, 23), odometer_km: 462_512)

      expect { expect(form.save).to be_falsey }.not_to change(VehicleComponentChange, :count)
      expect(form.errors.full_messages).to eq(['Intervalo (km) não pode ficar em branco'])
    end

    it 'registers the arla filter of a Mercedes-Benz tractor' do
      form = described_class.new(tenant:, plate: 'TBR2J02', component_type: 'arla_filter', changed_on: Date.new(2026, 11, 23),
                                 odometer_km: 283_000, interval_km: 60_000)

      expect { expect(form.save).to be(true) }.to change(VehicleComponentChange, :count).by(1)
    end

    it 'rejects the arla filter of a tractor of another brand' do
      form = described_class.new(tenant:, plate: 'RHJ4E07', component_type: 'arla_filter', changed_on: Date.new(2026, 11, 23),
                                 odometer_km: 462_512, interval_km: 60_000)

      expect { expect(form.save).to be_falsey }.not_to change(VehicleComponentChange, :count)
      expect(form.errors.full_messages).to eq(['Item só pode ser registrado em cavalos Mercedes-Benz'])
    end

    context 'when the plate is a trailer' do
      let!(:trailer) { create(:atua_vehicle, tenant:, plate: 'BEV4G50', category: 'Carreta', ownership: 'Próprio') }

      it 'rejects a plate out of the own tractors, a future date and invalid kilometers' do
        form = described_class.new(tenant:, plate: trailer.plate, component_type: 'oil', changed_on: Date.new(2026, 12, 3), odometer_km: -1,
                                   interval_km: 0)

        expect { expect(form.save).to be_falsey }.not_to change(VehicleComponentChange, :count)
        expect(form.errors.full_messages).to contain_exactly('Placa não é um cavalo da frota própria', 'Data da troca não pode ser no futuro',
                                                             'KM na troca deve ser maior ou igual a 0', 'Intervalo (km) deve ser maior que 0')
      end
    end

    context 'when the change already exists' do
      let!(:oil_change) { create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', odometer_km: 400_000) }

      it 'updates the change' do
        form = described_class.for_change(oil_change)
        form.assign_attributes(odometer_km: 401_000, interval_km: 50_000)

        expect { expect(form.save).to be(true) }.not_to change(VehicleComponentChange, :count)
        expect(oil_change.reload).to have_attributes(odometer_km: 401_000, interval_km: 50_000)
      end

      it 'clears the review mark of an estimated odometer' do
        oil_change.update!(odometer_review: true)
        form = described_class.for_change(oil_change)
        form.assign_attributes(odometer_km: 401_000)

        expect(form.save).to be(true)
        expect(oil_change.reload).to have_attributes(odometer_km: 401_000, odometer_review_at: nil)
      end
    end
  end
end
