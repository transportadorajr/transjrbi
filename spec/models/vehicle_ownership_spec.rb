require 'rails_helper'

RSpec.describe VehicleOwnership do
  let(:tenant) { create(:tenant) }

  describe '.for' do
    context 'with vehicles registered in Atua and an own fleet list' do
      before do
        create(:atua_vehicle, tenant:, plate: 'MGA6A60', ownership: 'Próprio')
        create(:atua_vehicle, tenant:, plate: 'ABV5G65', ownership: 'Terceiro')
        create(:atua_vehicle, tenant:, plate: 'MAM5101', ownership: 'Agregado')
        create(:atua_vehicle, tenant: create(:tenant), plate: 'AJR4391', ownership: 'Terceiro')
        create(:own_fleet, tenant:, plates: %w[AJR4391])
      end

      it 'reads the owner of each vehicle registered in Atua for the tenant' do
        ownership = described_class.for(tenant)

        expect(ownership).to be_known
        expect(ownership.third_party?('MGA6A60')).to be(false)
        expect(ownership.third_party?('abv-5g65')).to be(true)
        expect(ownership.third_party?('MAM5101')).to be(true)
        expect(ownership.third_party?('AJR4391')).to be(false)
      end

      it 'does not treat an own truck missing from the own fleet list as third party' do
        expect(described_class.for(tenant).third_party?('MGA6A60')).to be(false)
      end

      it 'falls back to the own fleet list for a plate not registered in Atua' do
        expect(described_class.for(tenant).third_party?('SEH2H90')).to be(true)
      end
    end

    context 'without vehicles and without an own fleet' do
      it 'treats no plate as third party' do
        ownership = described_class.for(tenant)

        expect(ownership).not_to be_known
        expect(ownership.third_party?('SEH2H90')).to be(false)
      end
    end
  end

  describe '#third_party?' do
    let(:ownership) { described_class.new(vehicles: { 'ABV5G65' => 'Agregado', 'MGA6A60' => 'Próprio' }, own_fleet_plates: %w[AJR4391]) }

    it 'treats the third-party and the aggregated owners as third party' do
      expect(ownership.third_party?('SEH2H90', 'Terceiro')).to be(true)
      expect(ownership.third_party?('SEH2H90', 'Agregado')).to be(true)
      expect(ownership.third_party?('SEH2H90', 'Próprio')).to be(false)
    end

    it 'uses the ownership of the transport document when the vehicle changed owner' do
      expect(ownership.third_party?('MGA6A60', 'Terceiro')).to be(true)
      expect(ownership.third_party?('ABV5G65', 'Próprio')).to be(false)
    end

    it 'uses the registered vehicle when the transport document has no ownership' do
      expect(ownership.third_party?('ABV5G65', '')).to be(true)
      expect(ownership.third_party?('MGA6A60', nil)).to be(false)
    end

    it 'never treats the plates of the international billing as third party' do
      expect(ownership.third_party?('INT6R00', 'Terceiro')).to be(false)
      expect(ownership.third_party?('INT6R01')).to be(false)
    end

    it 'is false for a blank plate' do
      expect(ownership.third_party?(nil, 'Terceiro')).to be(false)
      expect(ownership.third_party?('')).to be(false)
    end
  end
end
