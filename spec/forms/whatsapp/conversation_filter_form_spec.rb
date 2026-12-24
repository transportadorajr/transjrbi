require 'rails_helper'

RSpec.describe Whatsapp::ConversationFilterForm do
  it 'accepts no filter and a period open on one side' do
    expect(described_class.new).to be_valid
    expect(described_class.new(start_date: '2026-12-01')).to be_valid
    expect(described_class.new(end_date: '2026-12-01')).to be_valid
  end

  it 'accepts a period of a single day' do
    expect(described_class.new(start_date: '2026-12-01', end_date: '2026-12-01')).to be_valid
  end

  it 'refuses an end before the start' do
    form = described_class.new(start_date: '2026-12-02', end_date: '2026-12-01')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Mensagens até não pode ser anterior à data inicial'])
  end
end
