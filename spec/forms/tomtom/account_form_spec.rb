require 'rails_helper'

RSpec.describe Tomtom::AccountForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates the account with the api key' do
      form = described_class.for_tenant(tenant)
      form.api_key = ' new-key '

      expect { expect(form.save).to be(true) }.to change(Tomtom::Account, :count).by(1)
      expect(tenant.reload.tomtom_account.api_key).to eq('new-key')
    end

    it 'requires the api key' do
      form = described_class.for_tenant(tenant)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Chave da API não pode ficar em branco')
    end

    it 'keeps the stored api key when it is left blank' do
      account = create(:tomtom_account, tenant:, api_key: 'old-key')
      form = described_class.for_tenant(tenant)

      expect(form.save).to be(true)
      expect(account.reload.api_key).to eq('old-key')
    end
  end
end
