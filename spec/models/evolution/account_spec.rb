require 'rails_helper'

RSpec.describe Evolution::Account do
  describe 'validations' do
    it 'rejects a url that is not an http url' do
      account = build(:evolution_account, url: 'whatsapp.example.test')

      expect(account).not_to be_valid
      expect(account.errors.full_messages).to eq(['URL da Evolution API não é válido'])
    end

    context 'with an account of the tenant' do
      let!(:account) { create(:evolution_account) }

      it 'allows a single account per tenant' do
        expect(build(:evolution_account, tenant: account.tenant)).not_to be_valid
      end
    end
  end

  describe '#configured?' do
    it 'needs the url and the global key' do
      expect(build(:evolution_account)).to be_configured
      expect(build(:evolution_account, url: nil)).not_to be_configured
      expect(build(:evolution_account, api_key: '')).not_to be_configured
    end
  end

  describe 'encryption' do
    let!(:account) { create(:evolution_account) }

    it 'encrypts the global key' do
      stored = described_class.connection.select_value("SELECT api_key FROM evolution_accounts WHERE id = #{account.id}")

      expect(stored).to be_present
      expect(stored).not_to include('global-api-key')
      expect(account.reload.api_key).to eq('global-api-key')
    end
  end
end
