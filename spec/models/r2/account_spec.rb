require 'rails_helper'

RSpec.describe R2::Account do
  context 'with the credentials' do
    before { stub_r2_credentials }

    it 'is configured with the account id and the bucket' do
      expect(build(:r2_account)).to be_configured
      expect(build(:r2_account, account_id: nil)).not_to be_configured
      expect(build(:r2_account, bucket: nil)).not_to be_configured
    end
  end

  context 'without the credentials' do
    before { stub_r2_credentials(secret_access_key: nil) }

    it 'is not configured' do
      expect(build(:r2_account)).not_to be_configured
    end
  end

  context 'with an account of the tenant' do
    let!(:account) { create(:r2_account) }

    it 'allows a single account per tenant' do
      expect(build(:r2_account, tenant: account.tenant)).not_to be_valid
    end
  end
end
