require 'rails_helper'

RSpec.describe RevenueProjection::MonthFactor do
  it 'requires the month, the value and the moment it was learned' do
    factor = build(:revenue_projection_month_factor, month: nil, value: nil, learned_at: nil)

    expect(factor).not_to be_valid
    expect(factor.errors.attribute_names).to eq(%i[month value learned_at])
  end

  context 'with the factor of a month already stored' do
    let!(:factor) { create(:revenue_projection_month_factor) }

    it 'stores a single factor of each month per tenant' do
      expect(build(:revenue_projection_month_factor, tenant: factor.tenant)).not_to be_valid
      expect { build(:revenue_projection_month_factor, tenant: factor.tenant).save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  it 'is learned only with enough days of the month' do
    expect(build(:revenue_projection_month_factor, observations_count: 14)).not_to be_learned
    expect(build(:revenue_projection_month_factor, observations_count: 15)).to be_learned
  end
end
