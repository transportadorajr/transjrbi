require 'rails_helper'

RSpec.describe Copilot::AnswerMessageJob do
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, tenant:, phone: '5511999999999') }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant:, provider_type: :evolution) }

  before do
    create(:open_ai_account, tenant:)
    allow(Rails.error).to receive(:report)
  end

  it 'answers the message' do
    allow(Copilot::AnswerMessageCommand).to receive(:call)

    described_class.perform_now(whatsapp_message.id)

    expect(Copilot::AnswerMessageCommand).to have_received(:call).with(whatsapp_message)
  end

  context 'with a message of another phone' do
    let!(:other_message) { create(:whatsapp_message, tenant:, phone: '5511988888888') }

    it 'handles the messages of each phone one at a time' do
      keys = [whatsapp_message, other_message].map { |message| described_class.new(message.id).good_job_concurrency_key }

      expect(keys).to eq(["copilot-answer:#{tenant.id}:5511999999999", "copilot-answer:#{tenant.id}:5511988888888"])
    end
  end

  it 'tries again when the AI is unavailable, without apologizing yet' do
    allow(Copilot::AnswerMessageCommand).to receive(:call).and_raise(OpenAi::UnavailableError)

    expect { described_class.perform_now(whatsapp_message.id) }.to have_enqueued_job(described_class).with(whatsapp_message.id).once
    expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    expect(Rails.error).not_to have_received(:report)
  end

  it 'apologizes at once and reports the error when the account has no balance' do
    allow(Copilot::GenerateAnswerCommand).to receive(:call).and_raise(OpenAi::QuotaExceededError, 'Sem saldo')

    expect { described_class.perform_now(whatsapp_message.id) }.to raise_error(OpenAi::QuotaExceededError)
    expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text: I18n.t('copilot.replies.failure'))).once
    expect(whatsapp_message.reload.copilot_message.error_message).to eq('Sem saldo')
    expect(Rails.error).to have_received(:report).with(an_instance_of(OpenAi::QuotaExceededError), severity: :error).once
  end

  it 'apologizes only after the last attempt' do
    allow(Copilot::GenerateAnswerCommand).to receive(:call).and_raise(OpenAi::RateLimitError)

    expect { perform_enqueued_jobs(only: described_class) { described_class.perform_later(whatsapp_message.id) } }
      .to raise_error(Minitest::UnexpectedError, /OpenAi::RateLimitError/)
    expect(Copilot::GenerateAnswerCommand).to have_received(:call).exactly(3).times
    expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
  end
end
