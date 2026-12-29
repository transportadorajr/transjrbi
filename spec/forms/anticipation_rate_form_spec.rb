require 'rails_helper'

RSpec.describe AnticipationRateForm do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }

  def build_form(**attributes)
    described_class.new(tenant:, customer_group_id: usiminas.id, valid_from: '2026-12-01', percentage: '1,23608', **attributes)
  end

  it 'saves the rate and enqueues the calculation' do
    expect { expect(build_form.save).to be(true) }.to change(AnticipationRate, :count).by(1)
      .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

    expect(AnticipationRate.last).to have_attributes(tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 1), percentage: BigDecimal('1.23608'))
  end

  it 'accepts a dot as the decimal separator and a zero rate' do
    expect(build_form(percentage: '1.23608').percentage_value).to eq(BigDecimal('1.23608'))
    expect(build_form(percentage: '0')).to be_valid
  end

  it 'requires every field' do
    form = build_form(customer_group_id: nil, valid_from: nil, percentage: '')

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to contain_exactly(:customer_group_id, :valid_from, :percentage)
  end

  it 'refuses a percentage that is not a number between 0 and 100' do
    %w[-1 100 99,999999 abc NaN Infinity].each do |percentage|
      form = build_form(percentage:)

      expect(form).not_to be_valid
      expect(form.errors[:percentage]).to eq(['deve ser maior ou igual a 0 e menor que 100'])
    end
  end

  it 'refuses a group of another tenant' do
    form = build_form(customer_group_id: create(:customer_group).id)

    expect(form).not_to be_valid
    expect(form.errors[:customer_group_id]).to eq(['não pertence a esta empresa'])
  end

  context 'with a rate of the group' do
    let!(:rate) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 1)) }

    it 'refuses another one with the same validity' do
      form = build_form

      expect(form).not_to be_valid
      expect(form.errors[:valid_from]).to eq(['já tem outra taxa deste grupo com esta vigência'])
    end

    it 'fills in and changes the rate' do
      form = described_class.for_anticipation_rate(rate)

      expect(form).to have_attributes(customer_group_id: usiminas.id, valid_from: Date.new(2026, 12, 1), percentage: '1,23608')

      form.percentage = '1,3'

      expect { form.save }.not_to change(AnticipationRate, :count)
      expect(rate.reload.percentage).to eq(BigDecimal('1.3'))
    end
  end
end
