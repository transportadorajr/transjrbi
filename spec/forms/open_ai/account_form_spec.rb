require 'rails_helper'

RSpec.describe OpenAi::AccountForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates the account with the api key and the default model' do
      form = described_class.for_tenant(tenant)
      form.api_key = ' new-key '

      expect { expect(form.save).to be(true) }.to change(OpenAi::Account, :count).by(1)
      expect(tenant.reload.open_ai_account).to have_attributes(api_key: 'new-key', default_model: 'gpt-6-luna')
    end

    it 'requires the api key and the model' do
      form = described_class.for_tenant(tenant)
      form.default_model = ''

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Chave da API não pode ficar em branco', 'Modelo não pode ficar em branco')
    end

    it 'refuses a model with an invalid name' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(api_key: 'new-key', default_model: 'GPT 6 Luna')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Modelo não é válido')
    end

    it 'changes the model and keeps the stored api key when it is left blank' do
      account = create(:open_ai_account, tenant:, api_key: 'old-key')
      form = described_class.for_tenant(tenant)
      form.default_model = 'gpt-6.1-terra'

      expect(form.save).to be(true)
      expect(account.reload).to have_attributes(api_key: 'old-key', default_model: 'gpt-6.1-terra')
    end
  end
end
