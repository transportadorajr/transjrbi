module Gerensat
  DEFAULT_URL = 'https://gerensat.dev.br/Api'.freeze

  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  class ConfigurationError < Error; end
  class RequestError < Error; end
  class AuthenticationError < RequestError; end

  class << self
    def configured?
      credential(:username).present? && credential(:password).present?
    end

    def username
      credential(:username) || raise(ConfigurationError, I18n.t('gerensat.errors.missing_credential', key: :username))
    end

    def password
      credential(:password) || raise(ConfigurationError, I18n.t('gerensat.errors.missing_credential', key: :password))
    end

    def url
      credential(:url) || DEFAULT_URL
    end

    private

    def credential(key)
      Rails.application.credentials.dig(:gerensat, key).presence
    end
  end
end
