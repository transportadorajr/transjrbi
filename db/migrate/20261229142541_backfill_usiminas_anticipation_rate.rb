class BackfillUsiminasAnticipationRate < ActiveRecord::Migration[8.1]
  def up
    [AnticipationRate, FreightExpense].each(&:reset_column_information)

    Tenant.find_each { |tenant| AnticipationRates::BackfillCommand.call(tenant) }
  end

  def down; end
end
