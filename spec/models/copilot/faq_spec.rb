require 'rails_helper'

RSpec.describe Copilot::Faq do
  it 'requires the tenant, the question and the answer' do
    faq = described_class.new

    expect(faq).not_to be_valid
    expect(faq.errors.attribute_names).to contain_exactly(:tenant, :question, :answer)
  end

  it 'accepts a question without category' do
    expect(build(:copilot_faq, category: nil)).to be_valid
  end

  context 'with a question created without a status' do
    let!(:faq) { create(:copilot_faq) }

    it 'is active by default and can be deactivated' do
      expect(described_class.activated).to eq([faq])

      faq.update!(activated: false)

      expect(described_class.not_activated).to eq([faq])
    end
  end

  describe 'filters and sorting of the listing' do
    let!(:tenant) { create(:tenant) }
    let!(:vacation) { create(:copilot_faq, tenant:, question: 'Quando tiro férias?', answer: 'Procure o RH.', category: 'RH') }
    let!(:receipt) { create(:copilot_faq, tenant:, question: 'árvore na pista, e agora?', answer: 'Avise 100% dos casos.', category: 'Estrada') }
    let!(:uniform) { create(:copilot_faq, tenant:, question: 'Onde pego o uniforme?', answer: 'No almoxarifado.', category: nil, activated: false) }

    it 'finds the text in the question or in the answer, ignoring accents and case' do
      expect(described_class.by_text('FERIAS')).to eq([vacation])
      expect(described_class.by_text('Almoxarífado')).to eq([uniform])
      expect(described_class.by_text('inexistente')).to be_empty
    end

    it 'treats the wildcards of the filter as plain text' do
      expect(described_class.by_text('100%')).to eq([receipt])
      expect(described_class.by_text('%')).to eq([receipt])
      expect(described_class.by_text('_')).to be_empty
    end

    it 'filters by category and status' do
      expect(described_class.by_category('RH')).to eq([vacation])
      expect(described_class.by_status('deactivated')).to eq([uniform])
      expect(described_class.statuses).to eq('Ativa' => :active, 'Inativa' => :deactivated)
    end

    it 'sorts by question and by category, leaving the blank category last' do
      expect(described_class.sorted_by('question', 'asc')).to eq([receipt, uniform, vacation])
      expect(described_class.sorted_by('category', 'asc')).to eq([receipt, vacation, uniform])
    end

    context 'with a repeated category and one of another tenant' do
      before do
        create(:copilot_faq, tenant:, category: 'RH')
        create(:copilot_faq, category: 'Outra empresa')
      end

      it 'lists each used category of the tenant once' do
        expect(tenant.copilot_faqs.categories).to eq(%w[Estrada RH])
      end
    end
  end

  describe '.search' do
    let!(:answer_match) { create(:copilot_faq, question: 'Quem aprova?', answer: 'A oficina cuida da manutenção.', category: nil) }
    let!(:question_match) { create(:copilot_faq, question: 'Como agendar manutenção?', answer: 'Fale com a oficina.') }

    before { create(:copilot_faq) }

    it 'ignores accents and inflections and puts a match in the question first' do
      expect(described_class.search('MANUTENCOES')).to eq([question_match, answer_match])
      expect(described_class.search('agendamento da manutencao').first).to eq(question_match)
    end

    it 'treats the operators of the search as plain text' do
      expect(described_class.search("oficina & | ! ' (")).to contain_exactly(answer_match, question_match)
      expect(described_class.search('de para')).to be_empty
    end
  end
end
