require 'rails_helper'

RSpec.describe Copilot::FaqForm do
  let!(:tenant) { create(:tenant) }

  describe '#save on create' do
    it 'creates an active question with normalized values, keeping the lines of the answer' do
      form = described_class.new(tenant:, question: '  Onde   abasteço? ', answer: " No posto.\r\nCom o cartão. ", category: ' Frota  ')

      expect { expect(form.save).to be(true) }.to change(Copilot::Faq, :count).by(1)
      expect(Copilot::Faq.last).to have_attributes(tenant:, question: 'Onde abasteço?', answer: "No posto.\nCom o cartão.", category: 'Frota')
      expect(Copilot::Faq.last).to be_activated
    end

    it 'stores a blank category as nil and an inactive question' do
      form = described_class.new(tenant:, question: 'Onde abasteço?', answer: 'No posto.', category: ' ', active: '0')

      expect { form.save }.to change(Copilot::Faq, :count).by(1)
      expect(Copilot::Faq.last.category).to be_nil
      expect(Copilot::Faq.last).not_to be_activated
    end

    it 'requires the question and the answer' do
      form = described_class.new(tenant:, question: ' ', answer: "\n")

      expect { expect(form.save).to be_falsey }.not_to change(Copilot::Faq, :count)
      expect(form.errors.full_messages).to contain_exactly('Pergunta não pode ficar em branco', 'Resposta não pode ficar em branco')
    end
  end

  context 'with a registered question' do
    let!(:faq) { create(:copilot_faq, tenant:) }

    it 'loads and updates it' do
      form = described_class.for_faq(faq)

      expect(form).to have_attributes(id: faq.id, persisted?: true, question: faq.question, answer: faq.answer, category: 'Documentos', active: true)

      form.assign_attributes(answer: 'Envie pelo aplicativo.')

      expect { expect(form.save).to be(true) }.not_to change(Copilot::Faq, :count)
      expect(faq.reload.answer).to eq('Envie pelo aplicativo.')
    end

    it 'changes only the status on activation' do
      expect(described_class.for_faq(faq).save_activation(false)).to be(true)
      expect(faq.reload).not_to be_activated
      expect(faq.answer).to eq('Entregue o comprovante no administrativo.')
    end

    context 'when another tenant has its own category' do
      before { create(:copilot_faq, category: 'Outra empresa') }

      it 'suggests only the categories of the tenant' do
        expect(described_class.new(tenant:).categories).to eq(['Documentos'])
      end
    end
  end
end
