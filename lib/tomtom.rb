module Tomtom
  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  class ConfigurationError < Error; end
  class RequestError < Error; end
  class RateLimitError < RequestError; end
  class NoRouteError < RequestError; end

  class << self
    def configured?(tenant)
      tenant&.tomtom_account&.configured? || false
    end

    def api_key(tenant)
      tenant&.tomtom_account&.api_key.presence || raise(ConfigurationError, I18n.t('tomtom.errors.missing_api_key'))
    end

    def table_name_prefix
      'tomtom_'
    end
  end
end
