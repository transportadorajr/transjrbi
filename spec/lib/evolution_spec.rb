require 'rails_helper'

RSpec.describe Evolution do
  describe '.configured?' do
    let!(:configured_account) { create(:evolution_account) }
    let!(:incomplete_account) { create(:evolution_account, api_key: nil) }
    let!(:tenant_without_account) { create(:tenant) }

    it 'is true only for a tenant with a configured account' do
      expect(described_class.configured?(configured_account.tenant)).to be(true)
      expect(described_class.configured?(incomplete_account.tenant)).to be(false)
      expect(described_class.configured?(tenant_without_account)).to be(false)
      expect(described_class.configured?(nil)).to be(false)
    end
  end
end
