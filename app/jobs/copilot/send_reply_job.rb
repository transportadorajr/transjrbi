module Copilot
  class SendReplyJob < ApplicationJob
    include GoodJob::ActiveJobExtensions::Concurrency

    self.log_arguments = false

    queue_with_priority 1
    queue_as :default
    retry_on Whatsapp::UnavailableError, wait: :polynomially_longer, attempts: 5
    after_discard do |job, error|
      whatsapp_message_id, text = job.arguments
      NotifyReplyFailureCommand.call(Whatsapp::Message.find_by(id: whatsapp_message_id), text, delivery_id: job.job_id, error:)
    end

    good_job_control_concurrency_with(
      perform_limit: 1,
      key: -> { "copilot-reply:#{Whatsapp::Message.where(id: arguments.first).pick(:tenant_id, :phone)&.join(':')}" },
    )

    def perform(whatsapp_message_id, text)
      DeliverReplyCommand.call(Whatsapp::Message.find(whatsapp_message_id), text, delivery_id: job_id)
    end
  end
end
