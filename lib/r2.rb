module R2
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class RequestError < Error; end

  CREDENTIAL_KEYS = %i[access_key_id secret_access_key].freeze

  class << self
    def configured?(tenant)
      tenant&.r2_account&.configured? || false
    end

    def account(tenant)
      account = tenant&.r2_account
      raise ConfigurationError, I18n.t('r2.errors.missing_account') unless account&.account_id.present? && account.bucket.present?

      account
    end

    def disk?
      Rails.configuration.x.r2.service == :disk
    end

    def disk_root
      Rails.configuration.x.r2.root
    end

    def credentials_configured?
      CREDENTIAL_KEYS.all? { |key| credential(key).present? }
    end

    def access_key_id
      credential!(:access_key_id)
    end

    def secret_access_key
      credential!(:secret_access_key)
    end

    def table_name_prefix
      'r2_'
    end

    private

    def credential(key)
      Rails.application.credentials.dig(:r2, key)
    end

    def credential!(key)
      credential(key).presence || raise(ConfigurationError, I18n.t('r2.errors.missing_credential', key: "r2.#{key}"))
    end
  end
end
