require 'rails_helper'

RSpec.describe Whatsapp do
  let(:tenant) { create(:tenant) }

  context 'without an account' do
    it 'is not configured and uses the default URL' do
      expect(described_class.configured?(tenant)).to be(false)
      expect(described_class.configured?(nil)).to be(false)
      expect(described_class.url(tenant)).to eq('https://wpp.riversoftware.tech')
    end

    it 'raises a configuration error naming the missing token' do
      expect { described_class.api_token(tenant) }.to raise_error(Whatsapp::ConfigurationError, /falta Token da API\. Configure a integração/)
      expect { described_class.webhook_token(tenant) }.to raise_error(Whatsapp::ConfigurationError, /falta Token do webhook/)
      expect { described_class.admin_token(nil) }.to raise_error(Whatsapp::ConfigurationError, /falta Token de administração/)
    end
  end

  context 'with an account' do
    before { create(:whatsapp_account, tenant:, api_token: 'api', webhook_token: 'webhook', admin_token: 'admin', url: 'https://other.example.test') }

    it 'reads the tokens and the URL of the account of the tenant' do
      expect(described_class.configured?(tenant)).to be(true)
      expect([described_class.api_token(tenant), described_class.webhook_token(tenant), described_class.admin_token(tenant), described_class.url(tenant)])
        .to eq(%w[api webhook admin https://other.example.test])
    end

    it 'does not read the account of another tenant' do
      expect(described_class.configured?(create(:tenant))).to be(false)
    end
  end
end
