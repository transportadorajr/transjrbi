module Copilot
  class AnswerMessageJob < ApplicationJob
    include GoodJob::ActiveJobExtensions::Concurrency

    TEMPORARY_ERRORS = [OpenAi::UnavailableError, OpenAi::RateLimitError, Whatsapp::UnavailableError, Whatsapp::UnknownDeliveryError].freeze

    queue_with_priority 1
    queue_as :default
    retry_on(*TEMPORARY_ERRORS, wait: 10.seconds, attempts: 3)
    after_discard { |job, error| FailAnswerCommand.call(Whatsapp::Message.find_by(id: job.arguments.first), error) }

    good_job_control_concurrency_with(
      perform_limit: 1,
      key: -> { "copilot-answer:#{Whatsapp::Message.where(id: arguments.first).pick(:tenant_id, :phone)&.join(':')}" },
    )

    def perform(whatsapp_message_id)
      AnswerMessageCommand.call(Whatsapp::Message.find(whatsapp_message_id))
    end
  end
end
