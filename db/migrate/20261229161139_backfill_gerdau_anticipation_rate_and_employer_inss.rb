class BackfillGerdauAnticipationRateAndEmployerInss < ActiveRecord::Migration[8.1]
  def up
    [AnticipationRate, FreightExpense].each(&:reset_column_information)

    Tenant.find_each do |tenant|
      AnticipationRates::BackfillCommand.call(tenant)
      FreightExpenses::CalculateEmployerInssCommand.call(tenant)
    end
  end

  def down; end
end
