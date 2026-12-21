module Evolution
  class ProvisionInstanceCommand
    DEFAULT_INSTANCE_NAME = 'copiloto-jr'.freeze
    WEBHOOK_PATH = '/webhooks/evolution'.freeze
    NAME_IN_USE = 403

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      require_server_access
      account.update!(instance_name: DEFAULT_INSTANCE_NAME) if account.instance_name.blank?

      created = client.exists?
      save_tokens(created:)
      create_instance unless created
      client.set_webhook(url: webhook_url)

      account
    end

    private

    attr_reader :tenant

    def account
      tenant.evolution_account
    end

    def require_server_access
      Evolution.url(tenant)
      Evolution.api_key(tenant)
    end

    def client
      InstancesClient.for(tenant)
    end

    def save_tokens(created:)
      account.with_lock do
        raise ConfigurationError, I18n.t('evolution.errors.unknown_instance_token', name: account.instance_name) if created && account.instance_token.blank?

        account.update!(
          instance_token: account.instance_token.presence || SecureRandom.hex(32),
          webhook_token: account.webhook_token.presence || SecureRandom.hex(32),
        )
      end
    end

    def create_instance
      client.create
    rescue Whatsapp::RequestError => e
      raise unless e.status == NAME_IN_USE && client.exists?
    end

    def webhook_url
      ActionDispatch::Http::URL.full_url_for(
        **Rails.application.config.action_mailer.default_url_options,
        host: Rails.application.config.x.app_host,
        protocol: Rails.application.config.force_ssl ? 'https' : 'http',
        path: WEBHOOK_PATH,
      )
    end
  end
end
