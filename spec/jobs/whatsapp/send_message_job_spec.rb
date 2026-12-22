require 'rails_helper'

RSpec.describe Whatsapp::SendMessageJob do
  let(:arguments) { { phone: '11999999999', text: 'Olá!' } }

  it 'sends the message' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments)

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, device: nil, tenant: nil, provider: nil, delivery_id: an_instance_of(String))
  end

  context 'with a device' do
    let!(:device) { create(:whatsapp_device) }

    it 'sends the message through it' do
      allow(Whatsapp::SendMessageCommand).to receive(:call)

      described_class.perform_now(**arguments, device:)

      expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, device:, tenant: nil, provider: nil, delivery_id: an_instance_of(String))
    end
  end

  context 'with a tenant' do
    let!(:tenant) { create(:tenant) }

    it 'sends the message from the shared number of the tenant' do
      allow(Whatsapp::SendMessageCommand).to receive(:call)

      described_class.perform_now(**arguments, tenant_id: tenant.id)

      expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, device: nil, tenant:, provider: nil, delivery_id: an_instance_of(String))
    end
  end

  it 'sends the message through the given provider' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments, provider: 'evolution')

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(hash_including(provider: 'evolution'))
  end

  it 'reports the error only after the last attempt' do
    allow(Rails.error).to receive(:report)
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { perform_enqueued_jobs { described_class.perform_later(**arguments) } }.to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)
    expect(Whatsapp::SendMessageCommand).to have_received(:call).exactly(5).times
    expect(Rails.error).to have_received(:report).with(an_instance_of(Whatsapp::UnavailableError), severity: :error).once
  end

  context 'with the account of the tenant' do
    let!(:account) { create(:whatsapp_account, api_token: 'shared-token', url: 'https://whatsapp.example.test') }

    it 'keeps a single failed message after the last attempt' do
      allow(Rails.error).to receive(:report)
      stub_request(:post, 'https://whatsapp.example.test/send-message').to_return(status: 503, body: { error: 'offline' }.to_json)

      expect { perform_enqueued_jobs { described_class.perform_later(**arguments, tenant_id: account.tenant_id) } }
        .to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)
      expect(WebMock).to have_requested(:post, 'https://whatsapp.example.test/send-message').times(5)
      expect(Whatsapp::Message.sent.count).to eq(1)
      expect(Whatsapp::Message.last).to have_attributes(tenant_id: account.tenant_id, status_type: 'failed', error_message: include('offline'))
    end
  end

  it 'tries again when the API is unavailable' do
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { described_class.perform_now(**arguments) }.to have_enqueued_job(described_class).with(**arguments).once
  end

  it 'does not try again when the message may have been sent' do
    allow(Rails.error).to receive(:report)
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::RequestError)

    expect { described_class.perform_now(**arguments) }.to raise_error(Whatsapp::RequestError)
    expect(described_class).not_to have_been_enqueued
    expect(Rails.error).to have_received(:report).with(an_instance_of(Whatsapp::RequestError), severity: :error).once
  end
end
