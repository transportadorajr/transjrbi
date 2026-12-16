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
end
