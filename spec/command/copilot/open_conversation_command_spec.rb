require 'rails_helper'

RSpec.describe Copilot::OpenConversationCommand do
  let!(:contact) { create(:copilot_contact) }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant: contact.tenant) }

  def call
    described_class.call(contact, whatsapp_message)
  end

  it 'starts a conversation and returns the same message when it runs again' do
    message = call

    expect(message.conversation).to have_attributes(contact:, tenant: contact.tenant, summary: nil)
    expect { expect(call).to eq(message) }.not_to change(Copilot::Message, :count)
  end

  context 'with a recent conversation' do
    let!(:conversation) { create(:copilot_conversation, contact:, started_at: 11.hours.ago) }

    it 'continues it' do
      freeze_time do
        expect(call.conversation).to eq(conversation)
        expect(conversation.reload.last_activity_at).to eq(Time.current)
      end
    end
  end

  context 'with an idle conversation' do
    let!(:conversation) { create(:copilot_conversation, contact:, started_at: 13.hours.ago, summary: 'Antigo') }

    before do
      create(:open_ai_account, tenant: contact.tenant)
      create(:copilot_message, conversation:)
    end

    it 'starts another one that inherits the summary of the whole previous one' do
      stub_open_ai(open_ai_text('Perguntou da placa ABC1D23.'))

      message = call

      expect(message.conversation).not_to eq(conversation)
      expect(message.conversation).to have_attributes(summary: 'Perguntou da placa ABC1D23.', summarized_at: nil)
      expect(message.reload).to have_attributes(input_tokens: 100, output_tokens: 10)
    end

    it 'inherits the last summary when the AI fails' do
      stub_open_ai(open_ai_error(400))

      expect(call.conversation.summary).to eq('Antigo')
    end
  end

  context 'with a conversation of another contact' do
    let!(:other_contact) { create(:copilot_contact, tenant: contact.tenant) }

    before { create(:copilot_conversation, contact: other_contact, summary: 'De outra pessoa') }

    it 'never uses it' do
      expect(call.conversation).to have_attributes(contact:, summary: nil)
    end
  end
end
