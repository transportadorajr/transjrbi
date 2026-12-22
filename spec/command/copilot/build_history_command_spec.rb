require 'rails_helper'

RSpec.describe Copilot::BuildHistoryCommand do
  let!(:conversation) { create(:copilot_conversation, summary: 'Falou da placa ABC1D23.', summarized_at: 1.hour.ago) }
  let(:tenant) { conversation.tenant }

  def exchange(body, reply: nil, created_at: Time.current, **attributes)
    create(:whatsapp_message, :sent, tenant:, body: reply, delivery_id: reply) if reply
    create(
      :copilot_message, conversation:, created_at:, reply_delivery_id: reply,
                        whatsapp_message: create(:whatsapp_message, tenant:, body:, **attributes.slice(:content_type)), **attributes.except(:content_type)
    )
  end

  def contents(message, **)
    described_class.call(message, **).map { |item| [item.role, item.content] }
  end

  context 'with messages before and after the summary' do
    let!(:question) { exchange('E agora?') }

    before do
      exchange('Já resumida', reply: 'Antiga', created_at: 2.hours.ago)
      exchange(nil, reply: 'Está em dia.', created_at: 30.minutes.ago, content_type: 'audioMessage', transcription: 'E a manutenção?')
      exchange('Olha', created_at: 20.minutes.ago, content_type: 'imageMessage')
    end

    it 'sends the summary, what came after it and the question' do
      expect(contents(question)).to eq(
        [
          [:user, 'Resumo do que já conversamos, só como contexto: Falou da placa ABC1D23.'],
          [:user, 'E a manutenção?'], [:assistant, 'Está em dia.'], [:user, '[foto] Olha'], [:user, 'E agora?']
        ],
      )
    end
  end

  context 'with a photo' do
    let!(:photo) { exchange('Que carga é essa?', content_type: 'imageMessage') }

    it 'sends it with its caption' do
      question = described_class.call(photo, image_url: 'data:image/png;base64,aaaa').last

      expect(question.contents.map(&:type)).to eq(%w[input_text input_image])
      expect(question.contents.first.text).to eq('[foto] Que carga é essa?')
      expect(question.contents.last.image_url).to eq('data:image/png;base64,aaaa')
    end
  end

  context 'with a long conversation' do
    let!(:question) { exchange('Atual') }

    before { 20.times { |index| exchange("Pergunta #{index}", created_at: (30 - index).minutes.ago) } }

    it 'limits the previous messages' do
      expect(contents(question).size).to eq(17)
    end
  end
end
