require 'rails_helper'

RSpec.describe Copilot::Conversation do
  it 'requires the tenant, the contact, the start and the last activity' do
    conversation = described_class.new

    expect(conversation).not_to be_valid
    expect(conversation.errors.attribute_names).to contain_exactly(:tenant, :contact, :started_at, :last_activity_at)
  end

  it 'accepts a conversation without summary' do
    expect(build(:copilot_conversation, summary: nil)).to be_valid
  end

  context 'with a contact of another tenant' do
    let!(:tenant) { create(:tenant) }
    let!(:contact) { create(:copilot_contact) }

    it 'refuses the contact' do
      conversation = build(:copilot_conversation, tenant:, contact:)

      expect(conversation).not_to be_valid
      expect(conversation.errors[:contact]).to eq(['deve ser da mesma empresa da conversa'])
    end
  end

  context 'with messages before and after the summary' do
    let!(:conversation) { create(:copilot_conversation) }
    let!(:newer) { create(:copilot_message, conversation:, created_at: 1.minute.ago) }
    let!(:older) { create(:copilot_message, conversation:, created_at: 1.hour.ago) }

    it 'returns in order the ones the summary does not cover' do
      expect(conversation.unsummarized_messages).to eq([older, newer])

      conversation.update!(summarized_at: older.reload.created_at)
      expect(conversation.unsummarized_messages).to eq([newer])
    end
  end

  context 'with conversations on both sides of the retention period' do
    let!(:expired) { create(:copilot_conversation, started_at: 181.days.ago) }

    before { create(:copilot_conversation, started_at: 181.days.ago, last_activity_at: 179.days.ago) }

    it 'expires by the last activity' do
      expect(described_class.expired).to eq([expired])
    end
  end

  context 'with a message' do
    let!(:message) { create(:copilot_message) }

    it 'removes its messages and keeps the WhatsApp ones' do
      expect { message.conversation.destroy! }
        .to change(Copilot::Message, :count).by(-1)
        .and not_change(Whatsapp::Message, :count)
    end
  end
end
