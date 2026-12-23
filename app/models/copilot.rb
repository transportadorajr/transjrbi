module Copilot
  class ReplyFailedError < StandardError; end

  class << self
    def table_name_prefix
      'copilot_'
    end
  end
end
