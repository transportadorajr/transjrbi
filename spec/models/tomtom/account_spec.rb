require 'rails_helper'

RSpec.describe Tomtom::Account do
  it 'is configured only with the api key' do
    expect(build(:tomtom_account)).to be_configured
    expect(build(:tomtom_account, api_key: nil)).not_to be_configured
  end

  it 'allows a single account per tenant' do
    account = create(:tomtom_account)

    expect(build(:tomtom_account, tenant: account.tenant)).not_to be_valid
  end

  it 'stores the api key encrypted' do
    account = create(:tomtom_account, api_key: 'tenant-key')

    expect(described_class.connection.select_value("SELECT api_key FROM tomtom_accounts WHERE id = #{account.id}")).not_to include('tenant-key')
  end
end
