module Evolution
  class InstancesClient < BaseClient
    CREATE_PATH = '/instance/create'.freeze
    WEBHOOK_PATH = 'webhook/set'.freeze
    WEBHOOK_EVENTS = %w[MESSAGES_UPSERT CONNECTION_UPDATE].freeze
    CREATED_SECRETS = [%w[hash], %w[qrcode code], %w[qrcode base64], %w[qrcode pairingCode]].freeze

    class << self
      def for(tenant)
        new(
          api_key: Evolution.api_key(tenant), url: Evolution.url(tenant), instance_name: Evolution.instance_name(tenant),
          webhook_token: tenant.evolution_account.webhook_token
        )
      end
    end

    def initialize(api_key:, url:, instance_name:, webhook_token: nil)
      super(api_key:, url:, instance_name:)
      @webhook_token = webhook_token
    end

    def create
      body = Entity.serialize(InstanceRequest.new(name: instance_name, integration: WHATSAPP_INTEGRATION, qr_code: true))

      CreatedInstance.cast(request(Net::HTTP::Post, CREATE_PATH, body:, response_secrets: CREATED_SECRETS))
    end

    def set_webhook(url:, events: WEBHOOK_EVENTS)
      token = webhook_token.presence || raise(Evolution.missing_credential_error(:webhook_token))
      body = Entity.serialize(
        WebhookRequest.new(enabled: true, url:, events:, by_events: false, base64: false, headers: { 'Authorization' => "Bearer #{token}" }),
      )

      Webhook.cast(request(Net::HTTP::Post, instance_path(WEBHOOK_PATH), body:))
    end

    private

    attr_reader :webhook_token

    def secrets
      [api_key, webhook_token]
    end
  end
end
