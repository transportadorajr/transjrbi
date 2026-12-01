require 'rails_helper'

RSpec.describe RevenueGoals::ReplicateMonthJob do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let(:previous_month) { Date.new(2026, 11, 1) }
  let(:month) { Date.new(2026, 12, 1) }

  around { |example| travel_to(Time.zone.local(2026, 12, 1, 0, 10)) { example.run } }

  before do
    create(:revenue_goal, tenant:, month: previous_month, amount_cents: 10_000_000)
    create(:revenue_goal, :vehicle, tenant:, month: previous_month, plate: 'AJR4391', amount_cents: 1_000_000)
    create(:revenue_goal, :truck_group, tenant:, month: previous_month, amount_cents: 11_000_000)
    create(:revenue_goal, :vehicle, tenant: other_tenant, month: previous_month, plate: 'RHJ5A50', amount_cents: 2_000_000)
  end

  it 'copies the goals of every tenant except the company goal' do
    expect { described_class.perform_now }.to change(RevenueGoal, :count).by(3)

    expect(tenant.revenue_goals.for_month(month).map { [it.target_type, it.plate, it.amount_cents] })
      .to contain_exactly(['vehicle', 'AJR4391', 1_000_000], ['truck_group', nil, 11_000_000])
    expect(other_tenant.revenue_goals.for_month(month).map { [it.target_type, it.plate, it.amount_cents] })
      .to contain_exactly(['vehicle', 'RHJ5A50', 2_000_000])
  end

  context 'when the month already has a goal entered' do
    let!(:entered_goal) { create(:revenue_goal, :vehicle, tenant:, month:, plate: 'AJR4391', amount_cents: 1_500_000) }

    it 'keeps the goals already entered in the month' do
      expect { described_class.perform_now }.to change(RevenueGoal, :count).by(2)

      expect(tenant.revenue_goals.for_month(month).vehicle.sole).to eq(entered_goal)
      expect(entered_goal.reload.amount_cents).to eq(1_500_000)
    end
  end

  it 'copies nothing when it runs again' do
    described_class.perform_now

    expect { described_class.perform_now }.not_to change(RevenueGoal, :count)
  end

  it 'is scheduled on the first day of every month right after midnight' do
    expect(GoodJob.configuration.cron.fetch(:revenue_goals_monthly_copy).slice(:cron, :class))
      .to eq(cron: '10 0 1 * * America/Sao_Paulo', class: 'RevenueGoals::ReplicateMonthJob')
  end
end
