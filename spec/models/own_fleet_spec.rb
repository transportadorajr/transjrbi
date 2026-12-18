require 'rails_helper'

RSpec.describe OwnFleet do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'accepts a single fleet per tenant' do
      create(:own_fleet, tenant:)

      expect(build(:own_fleet, tenant:)).not_to be_valid
      expect(build(:own_fleet, tenant: create(:tenant))).to be_valid
    end
  end

  describe '#goal_plates' do
    it 'leaves the plates excluded from the goals out' do
      own_fleet = build(:own_fleet, plates: %w[AJR4391 AVC4E64 BCN3I00], goal_excluded_plates: %w[AVC4E64])

      expect(own_fleet.goal_plates).to eq(%w[AJR4391 BCN3I00])
    end
  end
end
