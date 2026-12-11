require 'rails_helper'
require Rails.root.join('db/migrate/20261211200407_create_atua_expense_allocations')

RSpec.describe CreateAtuaExpenseAllocations do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:truck) { create(:atua_vehicle, tenant:) }
  let!(:freight) { create(:atua_transport_document, tenant:) }
  let!(:toll) { create(:atua_expense, tenant:, total_cents: 15_000, cost_object: freight) }
  let!(:tire) { create(:atua_expense, tenant:, total_cents: 200_000, cost_object: truck) }

  before { migration.down }

  after { Atua::ExpenseAllocation.reset_column_information }

  it 'allocates the whole total of every expense linked to a freight to that freight' do
    migration.up

    expect(Atua::ExpenseAllocation.pluck(:tenant_id, :expense_id, :transport_document_id, :amount_cents))
      .to eq([[tenant.id, toll.id, freight.id, 15_000]])
  end
end
