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

    context 'with the mailbox that receives the code' do
      let!(:account) { create(:atua_account, tenant:) }
      let(:form) { described_class.for_tenant(tenant) }

      it 'saves the access without the spaces of the app password' do
        form.assign_attributes(mailbox_address: ' integracao@transjr.test ', mailbox_password: 'abcd efgh ijkl mnop', mailbox_sender: 'codigo@atua.test')

        expect(form.save).to be(true)
        expect(account.reload).to have_attributes(mailbox_address: 'integracao@transjr.test', mailbox_password: 'abcdefghijklmnop',
                                                  mailbox_sender: 'codigo@atua.test')
      end

      it 'requires the password and the sender' do
        form.mailbox_address = 'integracao@transjr.test'

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to contain_exactly('Senha de app do Gmail não pode ficar em branco', 'Remetente do código não pode ficar em branco')
      end

      it 'rejects invalid addresses' do
        form.assign_attributes(mailbox_address: 'integracao', mailbox_password: 'app-password', mailbox_sender: 'atua')

        expect(form.save).to be_falsey
        expect(form.errors.attribute_names).to contain_exactly(:mailbox_address, :mailbox_sender)
      end

      context 'when it is already configured' do
        before { account.update!(mailbox_address: 'integracao@transjr.test', mailbox_password: 'app-password', mailbox_sender: 'codigo@atua.test') }

        it 'keeps the password left blank' do
          expect(form.mailbox_password).to be_nil
          expect(form.save).to be(true)
          expect(account.reload.mailbox_password).to eq('app-password')
        end

        it 'requires a new password when the address changes' do
          form.mailbox_address = 'outra@transjr.test'

          expect(form.save).to be_falsey
          expect(form.errors.full_messages).to eq(['Senha de app do Gmail não pode ficar em branco'])
        end

        it 'removes the password with the address' do
          form.mailbox_address = ''

          expect(form.save).to be(true)
          expect(account.reload).to have_attributes(mailbox_address: nil, mailbox_password: nil, password: 'secret-password')
        end
      end
    end
  end
end
