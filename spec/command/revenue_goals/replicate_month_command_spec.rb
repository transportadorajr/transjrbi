require 'rails_helper'

RSpec.describe RevenueGoals::ReplicateMonthCommand do
  let(:tenant) { create(:tenant) }
  let(:month) { Date.new(2026, 11, 1) }

  before do
    create(:revenue_goal, tenant:, month: month.prev_month, amount_cents: 10_000_000)
    create(:revenue_goal, :vehicle, tenant:, month: month.prev_month, plate: 'AJR4391', amount_cents: 1_000_000)
    create(:revenue_goal, :vehicle, tenant:, month: month.prev_month, plate: 'RHJ5A50', amount_cents: 2_000_000)
    create(:revenue_goal, :vehicle, tenant:, month:, plate: 'RHJ5A50', amount_cents: 2_500_000)
    create(:revenue_goal, tenant: create(:tenant), month: month.prev_month, amount_cents: 7_000_000)
  end

  it 'copies the goals of the previous month that are missing in the month' do
    expect { described_class.call(tenant, month) }.to change(RevenueGoal, :count).by(2)

    expect(tenant.revenue_goals.for_month(month).map { [it.target_type, it.plate, it.amount_cents] })
      .to contain_exactly(['company', nil, 10_000_000], ['vehicle', 'AJR4391', 1_000_000], ['vehicle', 'RHJ5A50', 2_500_000])
  end

  it 'copies the region goals' do
    region_goal = create(:revenue_goal, :region, tenant:, month: month.prev_month, amount_cents: 4_000_000)

    expect { described_class.call(tenant, month) }.to change(RevenueGoal, :count).by(3)

    expect(tenant.revenue_goals.for_month(month).region.sole).to have_attributes(macro_region_id: region_goal.macro_region_id, amount_cents: 4_000_000)
  end

  it 'copies the truck group goals' do
    truck_group_goal = create(:revenue_goal, :truck_group, tenant:, month: month.prev_month, amount_cents: 11_000_000)

    expect { described_class.call(tenant, month) }.to change(RevenueGoal, :count).by(3)

    expect(tenant.revenue_goals.for_month(month).truck_group.sole)
      .to have_attributes(truck_group_id: truck_group_goal.truck_group_id, amount_cents: 11_000_000)
  end

  context 'when the company goal is excluded' do
    let!(:region_goal) { create(:revenue_goal, :region, tenant:, month: month.prev_month, amount_cents: 4_000_000) }

    it 'skips the excluded target types' do
      expect { described_class.call(tenant, month, except: %w[company]) }.to change(RevenueGoal, :count).by(2)

      expect(tenant.revenue_goals.for_month(month).map { [it.target_type, it.plate, it.amount_cents] })
        .to contain_exactly(['vehicle', 'AJR4391', 1_000_000], ['vehicle', 'RHJ5A50', 2_500_000], ['region', nil, 4_000_000])
      expect(tenant.revenue_goals.for_month(month).region.sole.macro_region_id).to eq(region_goal.macro_region_id)
      expect(tenant.revenue_goals.for_month(month).company).to be_empty
    end
  end

  it 'copies nothing when it runs again' do
    described_class.call(tenant, month)

    expect { expect(described_class.call(tenant, month)).to be_empty }.not_to change(RevenueGoal, :count)
  end
end
