require 'rails_helper'

RSpec.describe Evolution do
  describe '.configured?' do
    it 'is true only for a tenant with a configured account' do
      expect(described_class.configured?(create(:evolution_account).tenant)).to be(true)
      expect(described_class.configured?(create(:evolution_account, api_key: nil).tenant)).to be(false)
      expect(described_class.configured?(create(:tenant))).to be(false)
      expect(described_class.configured?(nil)).to be(false)
    end
  end
end
