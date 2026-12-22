require 'rails_helper'

RSpec.describe Copilot::StartConnectionCommand do
  let!(:account) { create(:evolution_account) }
  let(:tenant) { account.tenant }
  let(:api_url) { account.url }

  before do
    stub_request(:get, "#{api_url}/instance/connectionState/copiloto-jr").to_return(body: { instance: { state: 'close' } }.to_json)
    stub_request(:post, "#{api_url}/webhook/set/copiloto-jr").to_return(status: 201, body: { enabled: true }.to_json)
    stub_request(:get, "#{api_url}/instance/connect/copiloto-jr").to_return(body: { code: '2@code' }.to_json)
  end

  it 'prepares the instance and asks the Evolution API for a QR code, whatever the provider of the tenant' do
    expect(tenant).to be_whatsapp_provider_river_whatsapp
    expect(described_class.call(tenant).code).to eq('2@code')
    expect(WebMock).to have_requested(:post, "#{api_url}/webhook/set/copiloto-jr").once
  end

  it 'can run again without creating another instance' do
    2.times { described_class.call(tenant) }

    expect(WebMock).not_to have_requested(:post, "#{api_url}/instance/create")
    expect(Evolution::Account.count).to eq(1)
  end

  it 'does not ask for a QR code when the instance cannot be prepared' do
    stub_request(:post, "#{api_url}/webhook/set/copiloto-jr").to_return(status: 503)

    expect { described_class.call(tenant) }.to raise_error(Whatsapp::UnavailableError)
    expect(WebMock).not_to have_requested(:get, "#{api_url}/instance/connect/copiloto-jr")
  end
end
