require 'rails_helper'

RSpec.describe Copilot::Message do
  describe '.by_period' do
    let!(:first) { create(:copilot_message, created_at: Time.zone.local(2026, 12, 1)) }
    let!(:last) { create(:copilot_message, created_at: Time.zone.local(2026, 12, 2, 23, 59)) }

    before { [Time.zone.local(2026, 11, 30, 23, 59), Time.zone.local(2026, 12, 3)].each { |created_at| create(:copilot_message, created_at:) } }

    it 'includes both days of the period entirely' do
      expect(described_class.by_period(Date.new(2026, 12, 1)..Date.new(2026, 12, 2))).to contain_exactly(first, last)
    end
  end

  it 'requires the tenant, the conversation and the WhatsApp message' do
    message = described_class.new

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:tenant, :conversation, :whatsapp_message)
  end

  it 'starts without tools, tokens and error' do
    expect(create(:copilot_message).reload).to have_attributes(tools_used: [], input_tokens: nil, output_tokens: nil, error_message: nil)
  end

  it 'stores the tokens, the tools and the error of the AI' do
    tools_used = [{ 'name' => 'agenda_manutencao', 'arguments' => { 'plate' => 'ABC1D23' } }]
    message = create(:copilot_message, input_tokens: 120, output_tokens: 0, tools_used:, error_message: 'Timeout')

    expect(message.reload).to have_attributes(input_tokens: 120, output_tokens: 0, tools_used:, error_message: 'Timeout')
  end

  context 'with an answered message' do
    let!(:message) { create(:copilot_message, reply_delivery_id: 'job-1') }

    it 'adds the tokens of each call to the AI' do
      2.times { message.register_usage(OpenAi::Usage.new(input_tokens: 10, output_tokens: 2)) }
      message.register_usage(nil)

      expect(message.reload).to have_attributes(input_tokens: 20, output_tokens: 4)
    end

    context 'with the reply that was sent' do
      let!(:reply) { create(:whatsapp_message, :sent, tenant: message.tenant, delivery_id: 'job-1') }

      it 'finds it by the job that sent it' do
        expect(message.reload).to have_attributes(reply:, answered?: true, valid?: true)
      end

      context 'with more parts' do
        let!(:second_part) { create(:whatsapp_message, :sent, tenant: message.tenant, body: 'Parte 2', first_delivery_id: 'job-1') }
        let!(:third_part) { create(:whatsapp_message, :sent, tenant: message.tenant, body: 'Parte 3', first_delivery_id: 'job-1') }

        it 'reads every part of it, in order' do
          expect(message.reload.reply_text).to eq("#{reply.body}\nParte 2\nParte 3")
        end
      end
    end

    context 'with a reply of another tenant' do
      let!(:reply) { create(:whatsapp_message, :sent, delivery_id: 'job-1') }

      it 'refuses it' do
        expect(message.reload).not_to be_valid
        expect(message.errors.to_hash).to eq(reply: ['deve ser da mesma empresa da mensagem'])
      end
    end
  end

  context 'without a reply' do
    let!(:message) { create(:copilot_message) }
    let!(:other_message) { create(:whatsapp_message, :sent, tenant: message.tenant) }

    it 'has no text of the reply' do
      expect(message.reply_text).to be_nil
    end
  end

  it 'refuses negative tokens and a missing list of tools' do
    message = build(:copilot_message, input_tokens: -1, output_tokens: 1.5, tools_used: nil)

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:input_tokens, :output_tokens, :tools_used)
  end

  context 'with a conversation and a WhatsApp message of another tenant' do
    let!(:tenant) { create(:tenant) }
    let!(:conversation) { create(:copilot_conversation) }
    let!(:whatsapp_message) { create(:whatsapp_message) }

    it 'refuses both' do
      message = build(:copilot_message, tenant:, conversation:, whatsapp_message:)

      expect(message).not_to be_valid
      expect(message.errors.to_hash).to eq(
        conversation: ['deve ser da mesma empresa da mensagem'], whatsapp_message: ['deve ser da mesma empresa da mensagem'],
      )
    end
  end

  context 'with a WhatsApp message already in a conversation' do
    let!(:message) { create(:copilot_message) }
    let(:whatsapp_message) { message.whatsapp_message }

    it 'refuses to use it again' do
      duplicate = build(:copilot_message, conversation: message.conversation, whatsapp_message:)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors.attribute_names).to contain_exactly(:whatsapp_message_id)
    end

    it 'is removed with it, even without callbacks' do
      expect { Whatsapp::Message.where(id: whatsapp_message.id).delete_all }.to change(described_class, :count).by(-1)
    end

    it 'is reached from it' do
      expect(whatsapp_message.reload.copilot_message).to eq(message)
    end
  end
end
