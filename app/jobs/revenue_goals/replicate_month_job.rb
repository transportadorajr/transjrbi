module RevenueGoals
  class ReplicateMonthJob < ApplicationJob
    EXCEPT_TARGET_TYPES = %w[company].freeze

    queue_with_priority 1
    queue_as :default

    def perform
      month = Date.current.beginning_of_month

      Tenant.find_each { |tenant| ReplicateMonthCommand.call(tenant, month, except: EXCEPT_TARGET_TYPES) }
    end
  end
end
