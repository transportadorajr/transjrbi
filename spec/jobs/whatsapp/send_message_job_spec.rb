require 'rails_helper'

RSpec.describe Whatsapp::SendMessageJob do
  let(:arguments) { { phone: '11999999999', text: 'Olá!' } }

  it 'sends the message' do
    allow(Whatsapp::SendMessageCommand).to receive(:call)

    described_class.perform_now(**arguments)

    expect(Whatsapp::SendMessageCommand).to have_received(:call).with(**arguments)
  end

  it 'tries again when the API is unavailable' do
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::UnavailableError)

    expect { described_class.perform_now(**arguments) }.to have_enqueued_job(described_class).with(**arguments).once
  end

  it 'does not try again when the message may have been sent' do
    allow(Whatsapp::SendMessageCommand).to receive(:call).and_raise(Whatsapp::RequestError)

    expect { described_class.perform_now(**arguments) }.to raise_error(Whatsapp::RequestError)
    expect(described_class).not_to have_been_enqueued
  end
end
