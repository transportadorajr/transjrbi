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
      credential(Account, tenant&.evolution_account, :url)
    end

    def api_key(tenant)
      credential(Account, tenant&.evolution_account, :api_key)
    end

    def instance_name(instance)
      credential(Instance, instance, :instance_name)
    end

    def instance_token(instance)
      credential(Instance, instance, :instance_token)
    end

    def missing_credential_error(model, key)
      ConfigurationError.new(I18n.t('evolution.errors.missing_credential', key: model.human_attribute_name(key)))
    end

    def table_name_prefix
      'evolution_'
    end

    private

    def credential(model, record, key)
      record&.public_send(key).presence || raise(missing_credential_error(model, key))
    end
  end
end
