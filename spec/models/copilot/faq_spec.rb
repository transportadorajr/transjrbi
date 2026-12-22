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
