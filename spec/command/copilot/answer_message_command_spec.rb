require 'rails_helper'

RSpec.describe Copilot::AnswerMessageCommand do
  let!(:tenant) { create(:tenant) }
  let(:attributes) { {} }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, phone: '551199999999', **attributes) }

  before { create(:open_ai_account, tenant:) }

  context 'with a registered contact' do
    let!(:contact) { create(:copilot_contact, tenant:, phone: '5511999999999') }

    it 'finds the contact without the ninth digit and answers it' do
      stub_open_ai(open_ai_text('Olá, Maria!'))

      described_class.call(whatsapp_message)

      expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, 'Olá, Maria!').once
      expect(whatsapp_message.reload.copilot_message.conversation.contact).to eq(contact)
    end

    it 'does not pay for the AI again when the message was already answered' do
      request = stub_open_ai(open_ai_text('Olá!'))

      2.times { described_class.call(Whatsapp::Message.find(whatsapp_message.id)) }

      expect(request).to have_been_requested.once
      expect(Copilot::SendReplyJob).to have_been_enqueued.once
    end

    context 'with the command that calls an attendant' do
      let(:attributes) { { body: ' Falar com um ATENDENTE! ' } }

      context 'with an administrative contact to warn' do
        let!(:attendant) { create(:copilot_contact, tenant:) }

        it 'confirms the request without calling the AI' do
          described_class.call(whatsapp_message)

          expect(WebMock).not_to have_requested(:any, /./)
          expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.attendant_requested')).once
          expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(phone: "+#{attendant.phone}")).once
        end
      end

      it 'does not promise an answer when there is nobody to warn' do
        described_class.call(whatsapp_message)

        expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.attendant_unavailable')).once
      end
    end

    context 'with a question that only mentions the attendant' do
      let(:attributes) { { body: 'O atendente já respondeu?' } }

      it 'leaves the answer to the AI' do
        stub_open_ai(open_ai_text('Ainda não sei.'))

        described_class.call(whatsapp_message)

        expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, 'Ainda não sei.').once
      end
    end

    context 'with a sticker' do
      let(:attributes) { { content_type: 'stickerMessage', body: nil } }

      it 'ignores it' do
        expect { described_class.call(whatsapp_message) }.not_to change(Copilot::Message, :count)
        expect(Copilot::SendReplyJob).not_to have_been_enqueued
      end
    end

    context 'with the limit of the contact reached and an audio' do
      let(:attributes) { { content_type: 'audioMessage', body: nil } }

      before { allow(Copilot::LimitContactCommand).to receive(:call).with(contact, whatsapp_message).and_return(:minute) }

      it 'neither downloads the audio nor calls the AI' do
        described_class.call(whatsapp_message)

        expect(WebMock).not_to have_requested(:any, /./)
        expect(Copilot::Message.count).to eq(0)
      end
    end

    context 'when it is deactivated' do
      before { contact.update!(activated: false) }

      it 'refuses it without calling the AI' do
        described_class.call(whatsapp_message)

        expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.unregistered')).once
        expect(Copilot::Message.count).to eq(0)
      end
    end

    context 'when its employee is dismissed and asks for an attendant' do
      let(:attributes) { { body: 'atendente' } }
      let!(:employee) { create(:employee, tenant:) }

      before do
        create(:copilot_contact, tenant:)
        contact.update!(employee:)
        EmployeeDismissalForm.new(employee:, dismissed_on: Date.current, severance_paid_on: nil).save
      end

      it 'refuses it without calling the AI or warning anyone' do
        described_class.call(whatsapp_message)

        expect(WebMock).not_to have_requested(:any, /./)
        expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.unregistered')).once
        expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
        expect(Copilot::Message.count).to eq(0)
      end
    end
  end

  context 'with a driver contact whose employee is inactive' do
    let!(:contact) { create(:copilot_contact, :driver, tenant:, phone: '5511999999999') }

    before { create(:employee, tenant:, driver: contact.driver, activated: false) }

    it 'refuses it without calling the AI' do
      described_class.call(whatsapp_message)

      expect(WebMock).not_to have_requested(:any, /./)
      expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.unregistered')).once
    end
  end

  context 'with a driver contact whose driver was removed driver was removed and an audio' do
    let(:attributes) { { content_type: 'audioMessage', body: nil } }
    let!(:contact) { create(:copilot_contact, :driver, tenant:, phone: '5511999999999') }

    before { contact.driver.destroy! }

    it 'refuses it without downloading the audio' do
      described_class.call(whatsapp_message)

      expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.unregistered')).once
    end
  end
end
