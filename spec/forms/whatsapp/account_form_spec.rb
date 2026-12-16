require 'rails_helper'

RSpec.describe Whatsapp::AccountForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates the account and leaves the url blank to use the default one' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(url: ' ', api_token: ' api ', webhook_token: 'webhook', admin_token: '')

      expect { expect(form.save).to be(true) }.to change(Whatsapp::Account, :count).by(1)
      expect(tenant.reload.whatsapp_account).to have_attributes(url: nil, api_token: 'api', webhook_token: 'webhook', admin_token: nil)
    end

    it 'requires the api and the webhook tokens' do
      form = described_class.for_tenant(tenant)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Token da API não pode ficar em branco', 'Token do webhook não pode ficar em branco')
    end

    it 'keeps the stored tokens left blank' do
      account = create(:whatsapp_account, tenant:)
      form = described_class.for_tenant(tenant)
      form.assign_attributes(url: 'https://other.example.test/', api_token: 'new-api')

      expect { expect(form.save).to be(true) }.not_to change(Whatsapp::Account, :count)
      expect(account.reload).to have_attributes(url: 'https://other.example.test', api_token: 'new-api', webhook_token: 'webhook-token',
                                                admin_token: 'admin-token')
    end
  end
end
