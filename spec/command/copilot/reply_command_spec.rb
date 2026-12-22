require 'rails_helper'

RSpec.describe Copilot::ReplyCommand do
  let!(:message) { create(:copilot_message, conversation: create(:copilot_conversation, started_at: 1.hour.ago)) }

  it 'links the reply to the job that sends it, once' do
    2.times { described_class.call(message.whatsapp_message, 'Oi!') }

    expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
    expect(message.reload.reply_delivery_id).to eq(enqueued_jobs.last['job_id'])
    expect(message.conversation.reload.last_activity_at).to be_within(1.minute).of(Time.current)
  end

  context 'with a message without conversation' do
    let!(:whatsapp_message) { create(:whatsapp_message) }

    it 'sends without a link' do
      described_class.call(whatsapp_message, 'Oi!')

      expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(phone: '+5511999999999', text: 'Oi!')).once
    end
  end
end
