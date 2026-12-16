require 'rails_helper'

RSpec.describe Whatsapp::Account do
  describe 'validations' do
    it 'rejects a url that is not an http url' do
      account = build(:whatsapp_account, url: 'wpp.example.test')

      expect(account).not_to be_valid
      expect(account.errors.full_messages).to eq(['URL da API não é válido'])
    end

    it 'allows a single account per tenant' do
      account = create(:whatsapp_account)

      expect(build(:whatsapp_account, tenant: account.tenant)).not_to be_valid
    end
  end

  describe '#configured?' do
    it 'needs the api and the webhook tokens' do
      expect(build(:whatsapp_account, admin_token: nil)).to be_configured
      expect(build(:whatsapp_account, api_token: nil)).not_to be_configured
      expect(build(:whatsapp_account, webhook_token: '')).not_to be_configured
    end
  end

  describe '#api_url' do
    it 'falls back to the default url' do
      expect(build(:whatsapp_account, url: nil).api_url).to eq('https://wpp.riversoftware.tech')
      expect(build(:whatsapp_account, url: 'https://other.example.test').api_url).to eq('https://other.example.test')
    end
  end

  describe '.webhook_token_valid?' do
    let!(:account) { create(:whatsapp_account, webhook_token: 'token-a') }
    let!(:other_account) { create(:whatsapp_account, webhook_token: 'token-b') }
    let!(:device) { create(:whatsapp_device, external_id: 'client-a', user: create(:user, tenant: account.tenant)) }

    it 'accepts only the token of the tenant of the device of the client' do
      expect(described_class.webhook_token_valid?('token-a', client_id: 'client-a')).to be(true)
      expect(described_class.webhook_token_valid?('token-b', client_id: 'client-a')).to be(false)
    end

    it 'accepts the token of any account when the client belongs to no device' do
      expect(described_class.webhook_token_valid?('token-b', client_id: 'shared-number')).to be(true)
      expect(described_class.webhook_token_valid?('token-a', client_id: '')).to be(true)
    end

    it 'refuses a blank or unknown token' do
      expect(described_class.webhook_token_valid?('', client_id: 'client-a')).to be(false)
      expect(described_class.webhook_token_valid?('token-c', client_id: '')).to be(false)
    end
  end
end
