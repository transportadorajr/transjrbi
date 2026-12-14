module Whatsapp
  class ReceiveMessageJob < ApplicationJob
    self.log_arguments = false

    queue_with_priority 1
    queue_as :default

    def perform(payload)
      ReceiveMessageCommand.call(payload)
    end
  end
end
