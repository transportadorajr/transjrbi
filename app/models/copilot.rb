module Copilot
  class AttendantUnavailableError < StandardError; end
  class ReplyFailedError < StandardError; end
  class EvaluationNotAllowedError < StandardError; end

  class << self
    def table_name_prefix
      'copilot_'
    end
  end
end
