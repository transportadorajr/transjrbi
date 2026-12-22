require 'rails_helper'

RSpec.describe Copilot::AnswerMessageCommand do
  let!(:tenant) { create(:tenant) }
  let(:attributes) { {} }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, phone: '551199999999', **attributes) }

  before { create(:open_ai_account, tenant:) }

  context 'with a registered contact' do
    let!(:contact) { create(:copilot_contact, tenant:, phone: '5511999999999') }

    it 'finds the contact without the ninth digit and answers on the provider that delivered the message' do
      stub_open_ai(open_ai_text('Olá, Maria!'))

      described_class.call(whatsapp_message)

      expect(Whatsapp::SendMessageJob).to have_been_enqueued
        .with(phone: '+551199999999', text: 'Olá, Maria!', tenant_id: tenant.id, provider: 'evolution').once
      expect(whatsapp_message.reload.copilot_message.conversation.contact).to eq(contact)
    end

    it 'does not pay for the AI again when the message was already answered' do
      request = stub_open_ai(open_ai_text('Olá!'))

      2.times { described_class.call(Whatsapp::Message.find(whatsapp_message.id)) }

      expect(request).to have_been_requested.once
      expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
    end

    context 'with a sticker' do
      let(:attributes) { { content_type: 'stickerMessage', body: nil } }

      it 'ignores it' do
        expect { described_class.call(whatsapp_message) }.not_to change(Copilot::Message, :count)
        expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
      end
    end

    context 'when it is deactivated' do
      before { contact.update!(activated: false) }

      it 'refuses it without calling the AI' do
        described_class.call(whatsapp_message)

        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text: I18n.t('copilot.replies.unregistered'))).once
        expect(Copilot::Message.count).to eq(0)
      end
    end
  end

  context 'with a driver contact whose driver was removed and an audio' do
    let(:attributes) { { content_type: 'audioMessage', body: nil } }
    let!(:contact) { create(:copilot_contact, :driver, tenant:, phone: '5511999999999') }

    before { contact.driver.destroy! }

    it 'refuses it without downloading the audio' do
      described_class.call(whatsapp_message)

      expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text: I18n.t('copilot.replies.unregistered'))).once
    end
  end
end
