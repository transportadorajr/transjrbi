require 'rails_helper'

RSpec.describe Integrations::ImportCredentialsCommand do
  let!(:tenant) { create(:tenant) }
  let(:credentials) do
    {
      atua: { base_url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password', device_cookie: 'cookie', device_hash: 'hash' },
      whatsapp: { url: 'https://wpp.example.test', api_token: 'api', webhook_token: 'webhook', admin_token: 'admin' },
      tomtom: { api_key: 'tomtom-key' },
    }
  end

  before { allow(Rails.application.credentials).to receive(:[]) { |key| credentials[key] } }

  def store_legacy_tenant_columns(atua_url:, atua_device_token:, atua_device_hash:)
    encryptor = ActiveRecord::Encryption.encryptor
    Tenant.where(id: tenant.id).update_all(atua_url:, atua_device_token: encryptor.encrypt(atua_device_token), atua_device_hash: encryptor.encrypt(atua_device_hash))
  end

  it 'copies the credentials to the accounts of the tenant' do
    expect { described_class.call(tenant) }
      .to change(Atua::Account, :count).by(1)
      .and change(Whatsapp::Account, :count).by(1)
      .and change(Tomtom::Account, :count).by(1)

    tenant.reload
    expect(tenant.atua_account).to have_attributes(url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password',
                                                   device_cookie: 'cookie', device_hash: 'hash')
    expect(tenant.whatsapp_account).to have_attributes(url: 'https://wpp.example.test', api_token: 'api', webhook_token: 'webhook', admin_token: 'admin')
    expect(tenant.tomtom_account.api_key).to eq('tomtom-key')
  end

  it 'prefers the Atua url and device stored in the tenant' do
    store_legacy_tenant_columns(atua_url: 'https://own.atua.com.br/adm', atua_device_token: 'own-cookie', atua_device_hash: 'own-hash')

    described_class.call(tenant)

    expect(tenant.reload.atua_account).to have_attributes(url: 'https://own.atua.com.br/adm', device_cookie: 'own-cookie', device_hash: 'own-hash',
                                                          username: 'transjr')
  end

  it 'can run again without changing the accounts' do
    described_class.call(tenant)
    tenant.tomtom_account.update!(api_key: 'changed-on-the-screen')

    expect { described_class.call(tenant) }.not_to change { [Atua::Account.count, Whatsapp::Account.count, Tomtom::Account.count] }
    expect(tenant.tomtom_account.reload.api_key).to eq('changed-on-the-screen')
  end

  context 'without credentials' do
    let(:credentials) { {} }

    it 'creates no account' do
      expect { described_class.call(tenant) }.not_to change { [Atua::Account.count, Whatsapp::Account.count, Tomtom::Account.count] }
    end
  end
end
