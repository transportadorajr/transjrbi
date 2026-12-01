class ReplicateDecemberRevenueGoals < ActiveRecord::Migration[8.1]
  MONTH = Date.new(2026, 12, 1)

  def up
    Tenant.find_each do |tenant|
      RevenueGoals::ReplicateMonthCommand.call(tenant, MONTH, except: RevenueGoals::ReplicateMonthJob::EXCEPT_TARGET_TYPES)
    end
  end

  def down; end
end
