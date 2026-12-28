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
    it 'needs the url, the global key and the instance name' do
      expect(build(:evolution_account, instance_token: nil, webhook_token: nil)).to be_configured
      expect(build(:evolution_account, url: nil)).not_to be_configured
      expect(build(:evolution_account, api_key: '')).not_to be_configured
      expect(build(:evolution_account, instance_name: nil)).not_to be_configured
    end
  end

  describe '#server_configured?' do
    it 'needs only the url and the global key' do
      expect(build(:evolution_account, instance_name: nil)).to be_server_configured
      expect(build(:evolution_account, url: nil)).not_to be_server_configured
      expect(build(:evolution_account, api_key: '')).not_to be_server_configured
    end
  end

  describe '.for_webhook' do
    let!(:account) { create(:evolution_account) }
    let!(:other_account) { create(:evolution_account, webhook_token: 'other-token') }

    it 'finds the account of the token and the instance' do
      expect(described_class.for_webhook('other-token', instance_name: 'copiloto-jr')).to eq(other_account)
      expect(described_class.for_webhook('other-token', instance_name: 'other')).to be_nil
      expect(described_class.for_webhook('wrong-token', instance_name: 'copiloto-jr')).to be_nil
      expect(described_class.for_webhook('', instance_name: 'copiloto-jr')).to be_nil
    end
  end

  describe 'encryption' do
    let!(:account) { create(:evolution_account) }

    it 'encrypts the keys and the tokens' do
      stored = described_class.connection.select_one("SELECT api_key, instance_token, webhook_token FROM evolution_accounts WHERE id = #{account.id}")

      expect(stored.values).to all(be_present)
      expect(stored.values.join).not_to match(/global-api-key|instance-token|webhook-token/)
      expect(account.reload).to have_attributes(api_key: 'global-api-key', instance_token: 'instance-token', webhook_token: 'webhook-token')
    end
  end

  describe 'readiness of a tenant' do
    let!(:ready_tenant) { create(:tenant) }
    let!(:other_tenant) { create(:tenant) }
    let!(:ready_account) { create(:evolution_account, tenant: ready_tenant, connection_status_type: 'connecting') }

    it 'is ready only with the account and the instance token' do
      expect(described_class.ready?(ready_tenant)).to be(true)
      expect(described_class.ready?(other_tenant)).to be(false)

      ready_account.update!(instance_token: nil)
      expect(described_class.ready?(ready_tenant)).to be(false)
    end

    it 'is disconnected without an account or when the connection is closed' do
      expect(described_class.disconnected?(ready_tenant)).to be(false)
      expect(described_class.disconnected?(other_tenant)).to be(true)

      ready_account.update!(connection_status_type: 'closed')
      expect(described_class.disconnected?(ready_tenant)).to be(true)
    end
  end
end
