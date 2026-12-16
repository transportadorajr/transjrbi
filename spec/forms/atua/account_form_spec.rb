require 'rails_helper'

RSpec.describe Atua::AccountForm do
  let(:tenant) { create(:tenant) }

  describe '.for_tenant' do
    it 'fills the form with the account without the secrets' do
      create(:atua_account, tenant:, url: 'https://teste.atua.com.br/adm', username: 'transjr', device_hash: 'hash')

      form = described_class.for_tenant(tenant)

      expect(form).to have_attributes(url: 'https://teste.atua.com.br/adm', username: 'transjr', password: nil, device_cookie: nil, device_hash: nil)
    end
  end

  describe '#save' do
    context 'without an account' do
      it 'creates the account with the normalized data' do
        form = described_class.for_tenant(tenant)
        form.assign_attributes(url: ' https://transjr.atua.com.br/adm/ ', username: ' transjr ', password: ' senha ', device_hash: ' hash ')

        expect { expect(form.save).to be(true) }.to change(Atua::Account, :count).by(1)
        expect(tenant.reload.atua_account).to have_attributes(url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'senha',
                                                              device_cookie: nil, device_hash: 'hash')
      end

      it 'requires the url, the username and the password' do
        form = described_class.for_tenant(tenant)

        expect { expect(form.save).to be_falsey }.not_to change(Atua::Account, :count)
        expect(form.errors.full_messages).to contain_exactly('URL da Atua não pode ficar em branco', 'Usuário não pode ficar em branco',
                                                             'Senha não pode ficar em branco')
      end
    end

    context 'with an account' do
      let!(:account) do
        create(:atua_account, tenant:, url: 'https://old.atua.com.br/adm', username: 'old', password: 'old-password', device_cookie: 'old-cookie',
                              device_hash: 'old-hash')
      end

      it 'keeps the secrets left blank' do
        form = described_class.for_tenant(tenant)
        form.assign_attributes(url: 'https://new.atua.com.br/adm', username: 'new', password: '', device_cookie: ' ', device_hash: 'new-hash')

        expect { expect(form.save).to be(true) }.not_to change(Atua::Account, :count)
        expect(account.reload).to have_attributes(url: 'https://new.atua.com.br/adm', username: 'new', password: 'old-password',
                                                  device_cookie: 'old-cookie', device_hash: 'new-hash')
      end

      it 'rejects a url that is not an http url' do
        form = described_class.for_tenant(tenant)
        form.url = 'ftp://atua'

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to contain_exactly('URL da Atua não é válido')
        expect(account.reload.url).to eq('https://old.atua.com.br/adm')
      end
    end
  end
end
