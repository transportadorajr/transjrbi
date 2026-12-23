module Evolution
  WHATSAPP_INTEGRATION = 'WHATSAPP-BAILEYS'.freeze
  CONNECTION_STATES = { open: 'open', connecting: 'connecting', closed: 'close' }.freeze

  class ConfigurationError < Whatsapp::ConfigurationError; end
  class DisconnectedError < Whatsapp::Error; end
  class UnhealthyError < Whatsapp::Error; end

  class << self
    def configured?(tenant)
      tenant&.evolution_account&.configured? || false
    end

    def url(tenant)
      credential(tenant, :url)
    end

    def api_key(tenant)
      credential(tenant, :api_key)
    end

    def instance_name(tenant)
      credential(tenant, :instance_name)
    end

    def instance_token(tenant)
      credential(tenant, :instance_token)
    end

    def missing_credential_error(key)
      ConfigurationError.new(I18n.t('evolution.errors.missing_credential', key: Account.human_attribute_name(key)))
    end

    def table_name_prefix
      'evolution_'
    end

    private

    def credential(tenant, key)
      tenant&.evolution_account&.public_send(key).presence || raise(missing_credential_error(key))
    end
  end
end
