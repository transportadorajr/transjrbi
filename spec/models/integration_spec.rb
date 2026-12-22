require 'rails_helper'

RSpec.describe Integration do
  describe '.all_for' do
    let!(:tenant) { create(:tenant) }
    let!(:account) { create(:tomtom_account, tenant:) }

    before { create(:atua_account) }

    it 'lists every integration with the account of the tenant' do
      integrations = described_class.all_for(tenant)

      expect(integrations.map { |integration| [integration.key, integration.account, integration.configured?] })
        .to eq([[:atua, nil, false], [:whatsapp, nil, false], [:tomtom, account, true], [:r2, nil, false], [:open_ai, nil, false]])
      expect(integrations.third.updated_at).to eq(account.updated_at)
      expect(integrations.first.updated_at).to be_nil
    end
  end
end
