require 'rails_helper'

RSpec.describe VehiclePosition do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'requires the plate and the sync time' do
      position = described_class.new(tenant:)

      expect(position).not_to be_valid
      expect(position.errors.attribute_names).to contain_exactly(:plate, :synced_at)
    end

    it 'keeps a single position per plate of the tenant' do
      create(:vehicle_position, tenant:, plate: 'RHJ4E07')

      expect(build(:vehicle_position, tenant:, plate: 'RHJ4E07')).not_to be_valid
      expect(build(:vehicle_position, plate: 'RHJ4E07')).to be_valid
    end
  end

  describe '#remaining_km' do
    it 'rounds the remaining distance to kilometers' do
      expect(build(:vehicle_position, remaining_distance_meters: 320_600).remaining_km).to eq(321)
    end

    it 'is empty without a trip in progress' do
      expect(build(:vehicle_position, remaining_distance_meters: nil).remaining_km).to be_nil
    end
  end

  describe '#at_base?' do
    it 'is true inside the base area of the tracker' do
      expect(build(:vehicle_position, reference: 'em Base Transportadora Jr, Cascavel, Pr')).to be_at_base
    end

    it 'is false near the base, in another area and without a reference' do
      references = ['2 km de Base Transportadora Jr, Cascavel, Pr', 'em Area Jr Foz do Iguacu - Porta Carona', 'em Basel', nil]

      expect(references.map { |reference| build(:vehicle_position, reference:).at_base? }).to all(be(false))
    end
  end

  describe '#moving?' do
    it 'reads the movement of the tracker' do
      expect(%w[M P].map { |movement_status| build(:vehicle_position, movement_status:).moving? }).to eq([true, false])
    end
  end

  describe '#outdated?' do
    it 'is true after two hours without a signal, or without its time' do
      freeze_time

      expect([2.hours.ago, 121.minutes.ago, nil].map { |recorded_at| build(:vehicle_position, recorded_at:).outdated? }).to eq([false, true, true])
    end
  end

  describe '#city and #state' do
    it 'reads them from the end of the address' do
      addresses = ['BR-376, km 180, Mandaguari - PR', 'Prx Autopista Buenos Aires-Rosario, RICARDO ROJAS - BA', 'CASCAVEL - PR']

      expect(addresses.map { |address| build(:vehicle_position, address:) }.map { |position| [position.city, position.state] })
        .to eq([%w[Mandaguari PR], ['RICARDO ROJAS', 'BA'], %w[CASCAVEL PR]])
    end

    it 'is empty without an address in the expected format' do
      positions = [nil, 'BR-376, km 180'].map { |address| build(:vehicle_position, address:) }

      expect(positions.flat_map { |position| [position.city, position.state] }).to all(be_nil)
    end
  end
end
