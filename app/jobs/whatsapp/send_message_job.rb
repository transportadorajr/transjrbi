module Whatsapp
  class SendMessageJob < ApplicationJob
    self.log_arguments = false

    queue_with_priority 1
    queue_as :default
    retry_on UnavailableError, wait: :polynomially_longer, attempts: 5
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(phone:, text:)
      SendMessageCommand.call(phone:, text:)
    end
  end
end
