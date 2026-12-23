require 'rails_helper'

RSpec.describe Copilot::FailAnswerCommand do
  let(:error) { OpenAi::UnavailableError.new('Fora do ar') }

  before { allow(Rails.error).to receive(:report) }

  context 'with a message waiting for the answer' do
    let!(:message) { create(:copilot_message) }

    it 'keeps the error and apologizes' do
      described_class.call(message.whatsapp_message, error)

      expect(message.reload).to have_attributes(error_message: 'Fora do ar', answered?: true)
      expect(Copilot::SendReplyJob).to have_been_enqueued.with(message.whatsapp_message_id, I18n.t('copilot.replies.failure')).once
    end
  end

  context 'with an answered message and one without conversation' do
    let!(:answered) { create(:copilot_message, reply_delivery_id: 'job-1') }
    let!(:whatsapp_message) { create(:whatsapp_message) }

    it 'only reports the error, as for a removed message' do
      [answered.whatsapp_message, whatsapp_message, nil].each { |item| described_class.call(item, error) }

      expect(Copilot::SendReplyJob).not_to have_been_enqueued
      expect(Rails.error).to have_received(:report).with(error, severity: :error).exactly(3).times
    end
  end
end
