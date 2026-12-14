module Whatsapp
  class DisconnectDeviceJob < ApplicationJob
    queue_with_priority 1
    queue_as :default
    retry_on RequestError, wait: :polynomially_longer, attempts: 5
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(device)
      DisconnectDeviceCommand.call(device)
    end
  end
end
