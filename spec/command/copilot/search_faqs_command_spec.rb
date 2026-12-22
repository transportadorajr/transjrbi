require 'rails_helper'

RSpec.describe Copilot::SearchFaqsCommand do
  let!(:contact) { create(:copilot_contact) }

  context 'with active, inactive and other tenant questions' do
    before do
      create(:copilot_faq, tenant: contact.tenant)
      create(:copilot_faq, tenant: contact.tenant, question: 'Comprovante antigo?', activated_at: nil)
      create(:copilot_faq, question: 'Comprovante de outra empresa?')
    end

    it 'returns only the active questions of the tenant' do
      expect(described_class.call(contact, question: 'comprovantes')).to eq(
        status: :ok,
        faqs: [{ question: 'Onde envio o comprovante de entrega?', answer: 'Entregue o comprovante no administrativo.', category: 'Documentos' }],
      )
    end

    it 'tells when nothing was found' do
      expect(described_class.call(contact, question: 'férias')).to eq(status: :not_found)
    end

    it 'asks for a question' do
      expect(described_class.call(contact, question: ' ')).to eq(status: :missing_filter)
    end
  end

  context 'with more matches than the limit' do
    before { create_list(:copilot_faq, 4, tenant: contact.tenant) }

    it 'returns at most three questions' do
      expect(described_class.call(contact, question: 'comprovante')[:faqs].size).to eq(3)
    end
  end
end
