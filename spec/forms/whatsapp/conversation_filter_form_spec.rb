require 'rails_helper'

RSpec.describe Whatsapp::ConversationFilterForm do
  it 'has no filter by default' do
    expect(described_class.new).to have_attributes(search: nil, period: nil, with_error: nil).and be_valid
  end

  it 'cleans the search' do
    expect(described_class.new(search: '  Maria   Souza ').search).to eq('Maria Souza')
    expect(described_class.new(search: ' ').search).to be_nil
  end

  it 'covers the whole days of the period' do
    form = described_class.new(start_date: '2026-12-01', end_date: '2026-12-02')

    expect(form.period).to eq(Date.new(2026, 12, 1).beginning_of_day..Date.new(2026, 12, 2).end_of_day)
  end

  it 'accepts a period open on one side' do
    expect(described_class.new(start_date: '2026-12-01').period).to eq(Date.new(2026, 12, 1).beginning_of_day..)
    expect(described_class.new(end_date: '2026-12-02').period).to eq(..Date.new(2026, 12, 2).end_of_day)
  end

  it 'refuses an end before the start' do
    form = described_class.new(start_date: '2026-12-02', end_date: '2026-12-01')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Mensagens até não pode ser anterior à data inicial'])
  end
end
