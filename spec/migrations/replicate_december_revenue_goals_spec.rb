require 'rails_helper'
require Rails.root.join('db/migrate/20261201170249_replicate_december_revenue_goals')

RSpec.describe ReplicateDecemberRevenueGoals do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let(:november) { Date.new(2026, 11, 1) }
  let(:december) { Date.new(2026, 12, 1) }

  context 'when November has goals and December is partly filled' do
    before do
      create(:revenue_goal, tenant:, month: november, amount_cents: 10_000_000)
      create(:revenue_goal, :vehicle, tenant:, month: november, plate: 'AJR4391', amount_cents: 1_000_000)
      create(:revenue_goal, :vehicle, tenant:, month: november, plate: 'RHJ5A50', amount_cents: 2_000_000)
      create(:revenue_goal, :vehicle, tenant:, month: december, plate: 'RHJ5A50', amount_cents: 2_500_000)
      create(:revenue_goal, :region, tenant: other_tenant, month: november, amount_cents: 4_000_000)
    end

    it 'copies the November goals of every tenant into December except the company goal' do
      expect { migration.up }.to change(RevenueGoal, :count).by(2)

      expect(tenant.revenue_goals.for_month(december).map { [it.target_type, it.plate, it.amount_cents] })
        .to contain_exactly(['vehicle', 'AJR4391', 1_000_000], ['vehicle', 'RHJ5A50', 2_500_000])
      expect(other_tenant.revenue_goals.for_month(december).map { [it.target_type, it.amount_cents] })
        .to contain_exactly(['region', 4_000_000])
    end

    it 'can run again without changing anything' do
      migration.up

      expect { migration.up }.not_to change(RevenueGoal, :count)
    end
  end
end
