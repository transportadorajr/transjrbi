require 'rails_helper'

RSpec.describe CopilotFaqsHelper do
  describe '#copilot_faqs_menu' do
    let!(:faq) { create(:copilot_faq) }

    it 'offers the actions only to who can update' do
      helper.define_singleton_method(:can?) { |*| true }

      expect(helper.copilot_faqs_menu(faq).pluck(:name)).to eq(%i[edit deactivate])

      faq.update!(activated: false)

      expect(helper.copilot_faqs_menu(faq).pluck(:name)).to eq(%i[edit activate])

      helper.define_singleton_method(:can?) { |*| false }

      expect(helper.copilot_faqs_menu(faq)).to be_empty
    end
  end

  describe '#copilot_faq_category' do
    it 'shows the category or a blank mark' do
      expect(helper.copilot_faq_category(build(:copilot_faq))).to eq('Documentos')
      expect(helper.copilot_faq_category(build(:copilot_faq, category: nil))).to eq(I18n.t('tax.blank'))
    end
  end

  describe '#copilot_faq_answer_excerpt' do
    it 'shortens a long answer in a single line' do
      excerpt = helper.copilot_faq_answer_excerpt(build(:copilot_faq, answer: "Primeira linha.\n#{'palavra ' * 40}"))

      expect(excerpt).to start_with('Primeira linha. palavra').and end_with('...')
      expect(excerpt.length).to be <= described_class::COPILOT_FAQ_ANSWER_LENGTH
    end

    it 'escapes the markup of the answer' do
      expect(helper.copilot_faq_answer_excerpt(build(:copilot_faq, answer: '<b>Oi</b>'))).to eq('&lt;b&gt;Oi&lt;/b&gt;')
    end
  end
end
