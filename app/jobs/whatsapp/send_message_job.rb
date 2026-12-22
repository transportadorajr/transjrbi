module Whatsapp
  class SendMessageJob < ApplicationJob
    self.log_arguments = false

    queue_with_priority 1
    queue_as :default
    retry_on UnavailableError, wait: :polynomially_longer, attempts: 5
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(phone:, text:, device: nil, tenant_id: nil, provider: nil)
      SendMessageCommand.call(
        phone:, text:, device:, provider:, tenant: tenant_id && Tenant.find_by(id: tenant_id), delivery_id: job_id,
      )
    end
  end
end
