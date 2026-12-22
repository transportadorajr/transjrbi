require 'rails_helper'

RSpec.describe OpenAi do
  let(:tenant) { create(:tenant) }

  describe '.configured?' do
    it 'depends on the account of the tenant' do
      create(:open_ai_account)

      expect(described_class.configured?(tenant)).to be(false)
      expect(described_class.configured?(nil)).to be(false)
      expect(described_class.configured?(create(:open_ai_account, tenant:).tenant.reload)).to be(true)
    end
  end

  describe '.api_key' do
    it 'raises a configuration error without an account' do
      expect { described_class.api_key(tenant) }.to raise_error(
        OpenAi::ConfigurationError, 'Configuração da OpenAI incompleta: falta a chave da API. Configure a integração no menu Integrações.'
      )
    end
  end
end
