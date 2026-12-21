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
end
