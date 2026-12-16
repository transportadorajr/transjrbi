require 'rails_helper'

RSpec.describe Atua::Account do
  describe 'validations' do
    it 'accepts a blank or an http url' do
      expect(build(:atua_account, url: nil)).to be_valid
      expect(build(:atua_account, url: 'https://transportadora.atua.com.br/adm')).to be_valid
      expect(build(:atua_account, url: 'http://localhost:4567/adm')).to be_valid
    end

    it 'rejects a url that is not an http url' do
      account = build(:atua_account, url: 'transportadora.atua.com.br')

      expect(account).not_to be_valid
      expect(account.errors.full_messages).to eq(['URL da Atua não é válido'])
    end

    it 'allows a single account per tenant' do
      account = create(:atua_account)

      expect(build(:atua_account, tenant: account.tenant)).not_to be_valid
    end
  end

  describe '#configured?' do
    it 'needs the url, the username and the password' do
      expect(build(:atua_account)).to be_configured
      expect(build(:atua_account, url: nil)).not_to be_configured
      expect(build(:atua_account, username: '')).not_to be_configured
      expect(build(:atua_account, password: nil)).not_to be_configured
    end
  end

  it 'stores the secrets encrypted' do
    account = create(:atua_account, password: 'secret-password', device_cookie: 'cookie', device_hash: 'hash')
    raw = described_class.connection.select_one("SELECT password, device_cookie, device_hash FROM atua_accounts WHERE id = #{account.id}")

    expect(raw['password']).not_to include('secret-password')
    expect(raw.values_at('device_cookie', 'device_hash')).not_to include('cookie', 'hash')
    expect(account.reload).to have_attributes(password: 'secret-password', device_cookie: 'cookie', device_hash: 'hash')
  end
end
