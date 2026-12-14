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

  class << self
    def configured?
      credential(:api_token).present? && credential(:webhook_token).present?
    end

    def api_token
      credential(:api_token) || raise(ConfigurationError, I18n.t('whatsapp.errors.missing_credential', key: :api_token))
    end

    def webhook_token
      credential(:webhook_token) || raise(ConfigurationError, I18n.t('whatsapp.errors.missing_credential', key: :webhook_token))
    end

    def admin_token
      credential(:admin_token) || raise(ConfigurationError, I18n.t('whatsapp.errors.missing_credential', key: :admin_token))
    end

    def url
      credential(:url) || DEFAULT_URL
    end

    def table_name_prefix
      'whatsapp_'
    end

    private

    def credential(key)
      Rails.application.credentials.dig(:whatsapp, key).presence
    end
  end
end
