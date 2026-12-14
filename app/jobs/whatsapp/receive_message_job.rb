module Whatsapp
  class ReceiveMessageJob < ApplicationJob
    self.log_arguments = false

    queue_with_priority 1
    queue_as :default
    after_discard { |_job, error| Rails.error.report(error, severity: :error) }

    def perform(payload, client_id: nil)
      ReceiveMessageCommand.call(payload, client_id:)
    end
  end
end
