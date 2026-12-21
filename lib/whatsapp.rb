module Whatsapp
  DEFAULT_URL = 'https://wpp.riversoftware.tech'.freeze

  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  class ConfigurationError < Error; end
  class InvalidMessageError < Error; end
  class DisconnectedDeviceError < Error; end
  class RequestError < Error; end
  class AuthenticationError < RequestError; end
  class UnavailableError < RequestError; end
  class UnknownDeliveryError < RequestError; end

  class << self
    def configured?(tenant)
      tenant&.whatsapp_account&.configured? || false
    end

    def url(tenant)
      tenant&.whatsapp_account&.api_url || DEFAULT_URL
    end

    def api_token(tenant)
      credential(tenant, :api_token)
    end

    def webhook_token(tenant)
      credential(tenant, :webhook_token)
    end

    def admin_token(tenant)
      credential(tenant, :admin_token)
    end

    def table_name_prefix
      'whatsapp_'
    end

    private

    def credential(tenant, key)
      tenant&.whatsapp_account&.public_send(key).presence ||
        raise(ConfigurationError, I18n.t('whatsapp.errors.missing_credential', key: Account.human_attribute_name(key)))
    end
  end
end
