require 'rails_helper'

RSpec.describe Copilot::PurgeExpiredConversationsCommand do
  before { freeze_time }

  context 'with an expired conversation' do
    let!(:contact) { create(:copilot_contact) }
    let!(:tenant) { contact.tenant }
    let!(:conversation) { create(:copilot_conversation, contact:, started_at: 181.days.ago, summary: 'Perguntou da carga.') }
    let!(:question) { create(:whatsapp_message, tenant:, provider_type: :evolution, sent_at: 181.days.ago) }
    let!(:reply) { create(:whatsapp_message, :sent, tenant:, provider_type: :evolution, delivery_id: 'job-1', sent_at: 181.days.ago) }

    before { create(:copilot_message, conversation:, whatsapp_message: question, reply_delivery_id: reply.delivery_id) }

    it 'deletes the messages, what the AI did and the conversation, keeping the contact' do
      2.times { described_class.call }

      expect([Whatsapp::Message, Copilot::Message, Copilot::Conversation].map(&:count)).to eq([0, 0, 0])
      expect(Copilot::Contact.all).to eq([contact])
    end
  end

  context 'with a conversation that is still active' do
    let!(:conversation) { create(:copilot_conversation, started_at: 200.days.ago, last_activity_at: 1.day.ago) }
    let!(:tenant) { conversation.tenant }
    let!(:old_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, sent_at: 200.days.ago) }
    let!(:recent_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, sent_at: 1.day.ago) }

    before { [old_message, recent_message].each { |whatsapp_message| create(:copilot_message, conversation:, whatsapp_message:) } }

    it 'deletes only the expired messages' do
      described_class.call

      expect(Whatsapp::Message.all).to eq([recent_message])
      expect(conversation.messages.map(&:whatsapp_message)).to eq([recent_message])
    end
  end

  context 'with messages that must be kept' do
    let!(:on_the_limit) { create(:whatsapp_message, provider_type: :evolution, sent_at: 180.days.ago) }
    let!(:personal) { create(:whatsapp_message, sent_at: 1.year.ago) }

    before { Whatsapp::Message.where(id: personal.id).update_all("provider_type = 'river_whatsapp'") }

    it 'keeps the ones within the period and the ones of the numbers of the users' do
      described_class.call

      expect(Whatsapp::Message.all).to contain_exactly(on_the_limit, personal)
    end
  end
end
