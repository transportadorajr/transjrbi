module Whatsapp
  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  class ConfigurationError < Error; end
  class InvalidMessageError < Error; end
  class IncompleteArchiveError < Error; end
  class RequestError < Error; end
  class AuthenticationError < RequestError; end
  class UnavailableError < RequestError; end
  class UnknownDeliveryError < RequestError; end

  class << self
    def table_name_prefix
      'whatsapp_'
    end
  end
end
