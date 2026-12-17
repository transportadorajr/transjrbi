require 'rails_helper'

RSpec.describe ThirdPartyReturnFilterForm do
  it 'defaults to the current month' do
    travel_to(Date.new(2026, 12, 17)) do
      form = described_class.new

      expect(form.period).to eq(Date.new(2026, 12, 1)..Date.new(2026, 12, 31))
      expect(form).to be_valid
      expect(form).not_to be_filtered
    end
  end

  it 'is filtered by any other period' do
    form = described_class.new(start_date: '2026-11-01', end_date: '2026-11-30')

    expect(form.period).to eq(Date.new(2026, 11, 1)..Date.new(2026, 11, 30))
    expect(form).to be_filtered
  end

  it 'does not accept an end date before the start date' do
    form = described_class.new(start_date: '2026-12-10', end_date: '2026-12-01')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Emitidos até não pode ser anterior à data inicial'])
  end

  it 'requires both dates once one of them is given' do
    form = described_class.new(start_date: '2026-12-10')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Emitidos até não pode ficar em branco'])
  end
end
