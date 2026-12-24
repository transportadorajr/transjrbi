require 'rails_helper'

RSpec.describe Copilot::PurgeExpiredConversationsCommand do
  before { freeze_time }

  context 'with an expired conversation' do
    let!(:contact) { create(:copilot_contact) }
    let!(:tenant) { contact.tenant }
    let!(:conversation) { create(:copilot_conversation, contact:, started_at: 181.days.ago, summary: 'Perguntou da carga.') }

    it 'deletes the conversation without messages, keeping the contact' do
      expect { 2.times { described_class.call } }.to change(Copilot::Conversation, :count).from(1).to(0)
      expect(Copilot::Contact.all).to eq([contact])
    end

    context 'with a message that was not archived yet' do
      let!(:message) { create(:whatsapp_message, tenant:, sent_at: 181.days.ago) }

      before { create(:copilot_message, conversation:, whatsapp_message: message) }

      it 'keeps the message and its conversation' do
        described_class.call

        expect(Whatsapp::Message.all).to eq([message])
        expect(Copilot::Conversation.all).to eq([conversation])
      end
    end
  end

  context 'with a conversation that is still active' do
    let!(:conversation) { create(:copilot_conversation, started_at: 200.days.ago, last_activity_at: 1.day.ago) }

    it 'keeps it' do
      described_class.call

      expect(Copilot::Conversation.all).to eq([conversation])
    end
  end
end
