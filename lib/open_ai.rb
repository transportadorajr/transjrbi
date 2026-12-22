module OpenAi
  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  class ConfigurationError < Error; end
  class InvalidArgumentsError < Error; end
  class RequestError < Error; end
  class AuthenticationError < RequestError; end
  class QuotaExceededError < RequestError; end
  class RateLimitError < RequestError; end
  class UnavailableError < RequestError; end

  class << self
    def configured?(tenant)
      tenant&.open_ai_account&.configured? || false
    end

    def api_key(tenant)
      tenant&.open_ai_account&.api_key.presence || raise(ConfigurationError, I18n.t('open_ai.errors.missing_api_key'))
    end

    def table_name_prefix
      'open_ai_'
    end
  end
end
