require 'rails_helper'

RSpec.describe Gerensat do
  def stub_credentials(values)
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    allow(Rails.application.credentials).to receive(:dig).with(:gerensat, anything) { |_scope, key| values[key] }
  end

  context 'with the credentials configured' do
    before { stub_credentials(username: 'api.test', password: 'secret') }

    it 'reads the credentials and falls back to the production url' do
      expect(described_class).to be_configured
      expect(described_class.username).to eq('api.test')
      expect(described_class.password).to eq('secret')
      expect(described_class.url).to eq('https://gerensat.dev.br/Api')
    end
  end

  context 'with another url in the credentials' do
    before { stub_credentials(username: 'api.test', password: 'secret', url: 'https://homologacao.example.test/Api') }

    it 'uses the configured url' do
      expect(described_class.url).to eq('https://homologacao.example.test/Api')
    end
  end

  context 'without the password' do
    before { stub_credentials(username: 'api.test', password: '') }

    it 'is not configured and raises a configuration error' do
      expect(described_class).not_to be_configured
      expect { described_class.password }
        .to raise_error(Gerensat::ConfigurationError, 'Configuração da Gerensat incompleta: falta gerensat.password nos credentials.')
    end
  end
end
