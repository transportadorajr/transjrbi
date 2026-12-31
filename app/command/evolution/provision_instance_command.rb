module Evolution
  class ProvisionInstanceCommand
    NAME_IN_USE = 403

    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def call
      require_server_access

      created = client.exists?
      save_tokens(created:)
      create_instance unless created
      client.set_webhook(url: webhook_url)

      instance
    end

    private

    attr_reader :instance

    def require_server_access
      Evolution.url(instance&.tenant)
      Evolution.api_key(instance&.tenant)
    end

    def client
      InstancesClient.for(instance)
    end

    def save_tokens(created:)
      instance.with_lock do
        raise ConfigurationError, I18n.t('evolution.errors.unknown_instance_token', name: instance.instance_name) if created && instance.instance_token.blank?

        instance.update!(
          instance_token: instance.instance_token.presence || SecureRandom.hex(32),
          webhook_token: instance.webhook_token.presence || SecureRandom.hex(32),
        )
      end
    end

    def create_instance
      client.create
    rescue Whatsapp::RequestError => e
      raise unless e.status == NAME_IN_USE && client.exists?
    end

    def webhook_url
      Rails.application.routes.url_helpers.webhooks_evolution_url(
        **Rails.application.config.action_mailer.default_url_options,
        host: Rails.application.config.x.app_host,
        protocol: Rails.application.config.force_ssl ? 'https' : 'http',
      )
    end
  end
end
