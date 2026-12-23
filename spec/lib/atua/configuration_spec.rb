require 'rails_helper'

RSpec.describe Atua::Configuration do
  let(:tenant) { build(:tenant) }
  let(:account_attributes) { { url: 'http://localhost:4567/adm', username: 'transjr', password: 'secret-password' } }

  before { tenant.atua_account = build(:atua_account, tenant:, **account_attributes) }

  describe '.for' do
    context 'with a complete account' do
      it 'reads the url, username and password of the account of the tenant' do
        configuration = described_class.for(tenant)

        expect(configuration.base_url).to eq('http://localhost:4567/adm')
        expect(configuration.username).to eq('transjr')
        expect(configuration.password).to eq('secret-password')
        expect(configuration.origin).to eq('http://localhost:4567')
      end

      it 'drops the trailing slash of the url' do
        tenant.atua_account.url = 'http://127.0.0.1:4567/adm/'

        expect(described_class.for(tenant).base_url).to eq('http://127.0.0.1:4567/adm')
      end
    end

    context 'when a field is missing' do
      let(:account_attributes) { { url: 'http://localhost:4567/adm', username: 'transjr', password: '' } }

      it 'raises a configuration error naming the field without its values' do
        expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError) { |error|
          expect(error.message).to eq('Configuração da Atua incompleta: falta password. Configure a integração no menu Integrações.')
          expect(error.message).not_to include('transjr')
        }
      end
    end

    context 'when the tenant has no Atua account' do
      before { tenant.atua_account = nil }

      it 'names every field' do
        expect { described_class.for(tenant) }
          .to raise_error(Atua::ConfigurationError, 'Configuração da Atua incompleta: falta base_url, username, password. Configure a integração no menu Integrações.')
      end
    end

    context 'without a tenant' do
      it 'names every field' do
        expect { described_class.for(nil) }.to raise_error(Atua::ConfigurationError, /falta base_url, username, password/)
      end
    end

    context 'when the url is not an http url' do
      let(:account_attributes) { { url: 'transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password' } }

      it 'raises a configuration error' do
        expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError, 'A URL base da Atua não é uma URL http/https válida.')
      end
    end

    context 'when the url points to a remote host outside production' do
      let(:account_attributes) { { url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password' } }

      it 'blocks the remote host' do
        expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError, /transjr\.atua\.com\.br/)
      end

      it 'allows the remote host only when explicitly requested' do
        expect(described_class.for(tenant, allow_remote_host: true).base_url).to eq('https://transjr.atua.com.br/adm')
      end

      it 'allows the remote host in production' do
        allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new('production'))

        expect(described_class.for(tenant).origin).to eq('https://transjr.atua.com.br')
      end
    end

    context 'when ATUA_BASE_URL is set' do
      let(:account_attributes) { { url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password' } }

      it 'overrides only the url in development' do
        allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new('development'))

        ClimateControl.modify(ATUA_BASE_URL: 'http://localhost:4567/adm') do
          configuration = described_class.for(tenant)

          expect(configuration.base_url).to eq('http://localhost:4567/adm')
          expect(configuration.username).to eq('transjr')
          expect(configuration.password).to eq('secret-password')
        end
      end

      it 'is ignored outside development' do
        ClimateControl.modify(ATUA_BASE_URL: 'http://localhost:4567/adm') do
          expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError, /transjr\.atua\.com\.br/)
        end
      end
    end

    context 'when the production access flag is on', flipper: :atua_production_access do
      let(:account_attributes) { { url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password' } }

      before { allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new('development')) }

      it 'reaches the production Atua ignoring ATUA_BASE_URL' do
        ClimateControl.modify(ATUA_BASE_URL: 'http://localhost:4567/adm') do
          configuration = described_class.for(tenant)

          expect(configuration.base_url).to eq('https://transjr.atua.com.br/adm')
          expect(configuration.source_type).to eq(:production)
        end
      end
    end

    context 'when the production access flag is off' do
      let(:account_attributes) { { url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password' } }

      before { allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new('development')) }

      it 'keeps the mock' do
        ClimateControl.modify(ATUA_BASE_URL: 'http://localhost:4567/adm') do
          configuration = described_class.for(tenant)

          expect(configuration.base_url).to eq('http://localhost:4567/adm')
          expect(configuration.source_type).to eq(:mock)
        end
      end

      it 'keeps blocking the remote host' do
        expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError, /transjr\.atua\.com\.br/)
      end
    end
  end

  describe 'device' do
    let(:device_cookie) { 'c_ds_dispositivo_transjr_9430=token123' }

    it 'has no device by default' do
      configuration = described_class.for(tenant)

      expect(configuration.device_cookie).to be_nil
      expect(configuration.device_hash).to be_nil
    end

    it 'reads the device cookie and hash from the account' do
      tenant.atua_account.assign_attributes(device_cookie:, device_hash: 'abc123hash')

      configuration = described_class.for(tenant)

      expect(configuration.device_cookie).to eq(device_cookie)
      expect(configuration.device_hash).to eq('abc123hash')
    end

    it 'prefers the ATUA_DEVICE_COOKIE override' do
      tenant.atua_account.device_cookie = 'c_ds_dispositivo_transjr_9430=stored'

      ClimateControl.modify(ATUA_DEVICE_COOKIE: device_cookie) do
        expect(described_class.for(tenant).device_cookie).to eq(device_cookie)
      end
    end

    it 'prefers the ATUA_DEVICE_HASH override' do
      tenant.atua_account.device_hash = 'stored-hash'

      ClimateControl.modify(ATUA_DEVICE_HASH: 'env-hash') do
        expect(described_class.for(tenant).device_hash).to eq('env-hash')
      end
    end
  end

  describe '#inspect' do
    it 'does not show the password' do
      expect(described_class.for(tenant).inspect).not_to include('secret-password')
    end
  end
end
