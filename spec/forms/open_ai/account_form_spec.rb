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

    it 'stores the optional token prices in cents and shows them back' do
      account = create(:open_ai_account, tenant:)
      form = described_class.for_tenant(tenant)
      form.assign_attributes(input_token_price: '0,25', output_token_price: '1.002,00')

      expect(form.save).to be(true)
      expect(account.reload).to have_attributes(input_token_price_cents: 25, output_token_price_cents: 100_200)
      expect(described_class.for_tenant(tenant.reload)).to have_attributes(input_token_price: '0,25', output_token_price: '1.002,00')
    end

    it 'removes the token prices when both are left blank' do
      account = create(:open_ai_account, tenant:, input_token_price_cents: 25, output_token_price_cents: 200)
      form = described_class.for_tenant(tenant)
      form.assign_attributes(input_token_price: '', output_token_price: '')

      expect(form.save).to be(true)
      expect(account.reload).to have_attributes(input_token_price_cents: nil, output_token_price_cents: nil, api_key: 'open-ai-key')
    end

    it 'requires both token prices and refuses the ones that are not positive' do
      create(:open_ai_account, tenant:)
      form = described_class.for_tenant(tenant)
      form.input_token_price = '0,25'

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Preço dos tokens de saída não pode ficar em branco')

      form.assign_attributes(input_token_price: 'abc', output_token_price: '0,00')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Preço dos tokens de entrada não é válido', 'Preço dos tokens de saída não é válido')
    end
  end
end
