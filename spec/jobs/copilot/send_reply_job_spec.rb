require 'rails_helper'

RSpec.describe Copilot::SendReplyJob do
  let!(:whatsapp_message) { create(:whatsapp_message, provider_type: :evolution) }

  before { allow(Rails.error).to receive(:report) }

  it 'delivers the reply under its own id' do
    allow(Copilot::DeliverReplyCommand).to receive(:call)
    job = described_class.new(whatsapp_message.id, 'Oi!')

    job.perform_now

    expect(Copilot::DeliverReplyCommand).to have_received(:call).with(whatsapp_message, 'Oi!', delivery_id: job.job_id)
  end

  it 'sends one reply at a time to each phone' do
    expect(described_class.new(whatsapp_message.id, 'Oi!').good_job_concurrency_key)
      .to eq("copilot-reply:#{whatsapp_message.tenant_id}:#{whatsapp_message.phone}")
  end

  it 'does not try again nor hide a message that may have been sent' do
    allow(Copilot::DeliverReplyCommand).to receive(:call).and_raise(Whatsapp::UnknownDeliveryError)

    expect { described_class.perform_now(whatsapp_message.id, 'Oi!') }.to raise_error(Whatsapp::UnknownDeliveryError)
    expect(described_class).not_to have_been_enqueued
    expect(Rails.error).to have_received(:report).with(an_instance_of(Copilot::ReplyFailedError), hash_including(severity: :error)).once
  end

  context 'with the Evolution API out of the air' do
    before do
      create(:evolution_instance, tenant: whatsapp_message.tenant)
      stub_request(:post, %r{\Ahttps://whatsapp.example.test/}).to_return(status: 503)
    end

    it 'marks the message as failed and warns the team only after the last attempt' do
      expect { perform_enqueued_jobs { described_class.perform_later(whatsapp_message.id, 'Oi!') } }
        .to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)

      expect(WebMock).to have_requested(:post, 'https://whatsapp.example.test/message/sendText/copiloto-jr').times(5)
      expect(Whatsapp::Message.sent.sole).to have_attributes(status_type: 'failed', body: 'Oi!')
      expect(Rails.error).to have_received(:report).with(an_instance_of(Copilot::ReplyFailedError), hash_including(severity: :error)).once
    end
  end
end
