module Whatsapp
  class ArchiveExpiredMessagesJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform
      Tenant.where(id: Message.expired.select(:tenant_id)).find_each { |tenant| ArchiveTenantMessagesJob.perform_later(tenant.id) }
    end
  end
end
