require 'rails_helper'

RSpec.describe Copilot::SummarizeConversationCommand do
  let!(:conversation) { create(:copilot_conversation, summary: 'Antes') }
  let(:tenant) { conversation.tenant }

  before { create(:open_ai_account, tenant:) }

  def add_messages(count)
    Array.new(count) do |index|
      whatsapp_message = create(:whatsapp_message, tenant:, body: "Pergunta #{index}.")
      create(:copilot_message, conversation:, whatsapp_message:, created_at: (60 - index).minutes.ago)
    end
  end

  context 'with few messages' do
    let!(:messages) { add_messages(14) }

    it 'waits until there are enough messages' do
      expect { described_class.call(conversation, message: messages.last) }.not_to(change { conversation.reload.attributes })
      expect(open_ai_requests).to be_empty
    end
  end

  context 'with enough messages' do
    let!(:messages) { add_messages(15) }

    it 'condenses the older messages, keeps the last ten and charges the message' do
      stub_open_ai(open_ai_text('Resumo novo'))

      described_class.call(conversation, message: messages.last)

      expect(conversation.reload.summary).to eq('Resumo novo')
      expect(conversation.unsummarized_messages).to eq(messages.last(10))
      expect(open_ai_requests.sole['input'].sole['content']).to include('Antes', 'Pergunta 4.').and not_include('Pergunta 5.')
      expect(messages.last.reload.input_tokens).to eq(100)
    end

    it 'keeps the conversation as it was when the AI fails' do
      stub_open_ai(open_ai_error(400))
      allow(Rails.error).to receive(:report)

      described_class.call(conversation, message: messages.last)

      expect(conversation.reload).to have_attributes(summary: 'Antes', summarized_at: nil)
      expect(Rails.error).to have_received(:report).with(an_instance_of(OpenAi::RequestError), severity: :error).once
    end
  end
end
