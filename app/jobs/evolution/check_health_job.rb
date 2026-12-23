module Evolution
  class CheckHealthJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform
      Account.where.not(instance_token: nil).preload(:tenant).find_each do |account|
        Rails.error.handle(severity: :error) { CheckHealthCommand.call(account) }
      end
    end
  end
end
