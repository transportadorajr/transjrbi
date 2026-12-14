require 'rails_helper'

RSpec.describe Whatsapp do
  context 'without credentials' do
    before { allow(Rails.application.credentials).to receive(:dig).with(:whatsapp, anything).and_return(nil) }

    it 'is not configured and uses the default URL' do
      expect(described_class).not_to be_configured
      expect(described_class.url).to eq('https://wpp.riversoftware.tech')
    end

    it 'raises a configuration error naming the missing credential' do
      expect { described_class.api_token }.to raise_error(Whatsapp::ConfigurationError, /whatsapp\.api_token/)
      expect { described_class.webhook_token }.to raise_error(Whatsapp::ConfigurationError, /whatsapp\.webhook_token/)
    end
  end

  context 'with credentials' do
    before do
      { api_token: 'api', webhook_token: 'webhook', url: 'https://other.example.test' }.each do |key, value|
        allow(Rails.application.credentials).to receive(:dig).with(:whatsapp, key).and_return(value)
      end
    end

    it 'reads the tokens and the URL' do
      expect(described_class).to be_configured
      expect([described_class.api_token, described_class.webhook_token, described_class.url]).to eq(%w[api webhook https://other.example.test])
    end
  end
end
