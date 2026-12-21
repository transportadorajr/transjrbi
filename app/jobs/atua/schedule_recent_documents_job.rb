module Atua
  class ScheduleRecentDocumentsJob < ApplicationJob
    REPORT_TYPES = %i[transport_documents disagreed_transport_documents].freeze
    PERIOD_DAYS = 30

    queue_with_priority 1
    queue_as :atua

    def perform
      yesterday = Date.current.yesterday

      ScheduleImportsCommand.call(REPORT_TYPES, start_date: yesterday - (PERIOD_DAYS - 1), end_date: yesterday)
    end
  end
end
