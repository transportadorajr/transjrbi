require 'rails_helper'

RSpec.describe Whatsapp::SendMessageJob do
  let(:arguments) { { phone: '11999999999', text: 'Olá!' } }

  it 'sends the message' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments)

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, device: nil)
  end

  context 'with a device' do
    let!(:device) { create(:whatsapp_device) }

    it 'sends the message through it' do
      allow(Whatsapp::SendMessageCommand).to receive(:call)

      described_class.perform_now(**arguments, device:)

      expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments, device:)
    end
  end

  it 'reports the error only after the last attempt' do
    allow(Rails.error).to receive(:report)
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { perform_enqueued_jobs { described_class.perform_later(**arguments) } }.to raise_error(Minitest::UnexpectedError, /Whatsapp::UnavailableError/)
    expect(Whatsapp::SendMessageCommand).to have_received(:call).exactly(5).times
    expect(Rails.error).to have_received(:report).with(an_instance_of(Whatsapp::UnavailableError), severity: :error).once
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
