require 'rails_helper'

RSpec.describe Copilot::FailAnswerCommand do
  let(:error) { OpenAi::UnavailableError.new('Fora do ar') }

  before { allow(Rails.error).to receive(:report) }

  it 'keeps the error and apologizes' do
    message = create(:copilot_message)

    described_class.call(message.whatsapp_message, error)

    expect(message.reload).to have_attributes(error_message: 'Fora do ar', answered?: true)
    expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text: I18n.t('copilot.replies.failure'))).once
  end

  it 'only reports when the message was answered, has no conversation or was removed' do
    answered = create(:copilot_message, reply_delivery_id: 'job-1')

    [answered.whatsapp_message, create(:whatsapp_message), nil].each { |item| described_class.call(item, error) }

    expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    expect(Rails.error).to have_received(:report).with(error, severity: :error).exactly(3).times
  end
end
