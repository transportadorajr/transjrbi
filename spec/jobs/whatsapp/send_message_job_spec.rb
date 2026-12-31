require 'rails_helper'

RSpec.describe Whatsapp::SendMessageJob do
  let(:arguments) { { phone: '11999999999', text: 'Olá!' } }

  it 'sends the message' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments)

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, tenant: nil, delivery_id: an_instance_of(String))
  end

  context 'with a tenant' do
    let!(:tenant) { create(:tenant) }

    it 'sends the message from the number of the tenant' do
      allow(Whatsapp::SendMessageCommand).to receive(:call)

      described_class.perform_now(**arguments, tenant_id: tenant.id)

      expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, tenant:, delivery_id: an_instance_of(String))
    end
  end

  it 'accepts the arguments of a job enqueued by the previous version' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments, device: nil, provider: 'evolution')

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, tenant: nil, delivery_id: an_instance_of(String))
  end

  it 'reports the error only after the last attempt' do
    allow(Rails.error).to receive(:report)
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { perform_enqueued_jobs { described_class.perform_later(**arguments) } }.to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)
    expect(Whatsapp::SendMessageCommand).to have_received(:call).exactly(5).times
    expect(Rails.error).to have_received(:report).with(an_instance_of(Whatsapp::UnavailableError), severity: :error).once
  end

  context 'with the instance of the tenant' do
    let!(:instance) { create(:evolution_instance) }

    it 'keeps a single failed message after the last attempt' do
      allow(Rails.error).to receive(:report)
      stub_request(:post, 'https://whatsapp.example.test/message/sendText/copiloto-jr').to_return(status: 503, body: { error: 'offline' }.to_json)

      expect { perform_enqueued_jobs { described_class.perform_later(**arguments, tenant_id: instance.tenant_id) } }
        .to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)
      expect(WebMock).to have_requested(:post, 'https://whatsapp.example.test/message/sendText/copiloto-jr').times(5)
      expect(Whatsapp::Message.sent.count).to eq(1)
      expect(Whatsapp::Message.last).to have_attributes(tenant_id: instance.tenant_id, status_type: 'failed', error_message: include('offline'))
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
