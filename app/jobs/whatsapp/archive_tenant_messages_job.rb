module Whatsapp
  class ArchiveTenantMessagesJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    retry_on R2::RequestError, wait: :polynomially_longer, attempts: 5
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(tenant_id)
      tenant = Tenant.find_by(id: tenant_id)

      ArchiveExpiredMessagesCommand.call(tenant) if tenant
    end
  end
end
