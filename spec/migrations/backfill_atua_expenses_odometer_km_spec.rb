require 'rails_helper'
require Rails.root.join('db/migrate/20261222171026_backfill_atua_expenses_odometer_km')

RSpec.describe BackfillAtuaExpensesOdometerKm do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }

  context 'when the description carries a plausible odometer' do
    let!(:expense) { create(:atua_expense, tenant:, code: 1, description: 'PLACA: AJR4391 KM: 407012 KM ANT: 405569 MEDIA KM/L: 5,5') }
    let!(:delimited) { create(:atua_expense, tenant:, code: 2, description: 'TROCA DE OLEO KM 1.112.548 PLACA AJR4391') }

    it 'fills in the current odometer' do
      migration.up

      expect(expense.reload.odometer_km).to eq(407_012)
      expect(delimited.reload.odometer_km).to eq(1_112_548)
    end
  end

  context 'when the description has no plausible odometer' do
    let!(:expenses) do
      ['KM: 1 COR: PRETO', 'RODOVIA BR 369, KM 521 S/N', 'KM: 46336643', 'KM: 99999999999999', 'MEDIA KM/L: 5,5', nil].map.with_index(1) do |description, code|
        create(:atua_expense, tenant:, code:, description:)
      end
    end

    it 'leaves the odometer blank' do
      migration.up

      expect(expenses.map { |expense| expense.reload.odometer_km }).to all(be_nil)
    end
  end
end
