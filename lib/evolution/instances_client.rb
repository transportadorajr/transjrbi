module Evolution
  class InstancesClient < BaseClient
    CREATE_PATH = '/instance/create'.freeze
    CONNECTION_STATE_PATH = 'instance/connectionState'.freeze
    NOT_FOUND = 404
    WEBHOOK_PATH = 'webhook/set'.freeze
    WEBHOOK_EVENTS = %w[MESSAGES_UPSERT CONNECTION_UPDATE].freeze
    CREATED_SECRETS = [%w[hash], %w[qrcode code], %w[qrcode base64], %w[qrcode pairingCode]].freeze

    class << self
      def for(instance)
        new(
          api_key: Evolution.api_key(instance&.tenant), url: Evolution.url(instance&.tenant), instance_name: Evolution.instance_name(instance),
          instance_token: instance.instance_token, webhook_token: instance.webhook_token
        )
      end
    end

    def initialize(api_key:, url:, instance_name:, instance_token: nil, webhook_token: nil)
      super(api_key:, url:, instance_name:)
      @instance_token = instance_token
      @webhook_token = webhook_token
    end

    def exists?
      request(Net::HTTP::Get, instance_path(CONNECTION_STATE_PATH))
      true
    rescue Whatsapp::RequestError => e
      raise unless e.status == NOT_FOUND

      false
    end

    def create
      attributes = { name: instance_name, token: instance_token.presence, integration: WHATSAPP_INTEGRATION, qr_code: true }.compact
      body = Entity.serialize(InstanceRequest.new(**attributes))

      CreatedInstance.cast(request(Net::HTTP::Post, CREATE_PATH, body:, response_secrets: CREATED_SECRETS))
    end

    def set_webhook(url:, events: WEBHOOK_EVENTS)
      token = webhook_token.presence || raise(Evolution.missing_credential_error(Instance, :webhook_token))
      body = Entity.serialize(
        WebhookRequest.new(enabled: true, url:, events:, by_events: false, base64: false, authorization: "Bearer #{token}"),
      )

      Webhook.cast(request(Net::HTTP::Post, instance_path(WEBHOOK_PATH), body:))
    end

    private

    attr_reader :instance_token, :webhook_token

    def secrets
      [api_key, instance_token, webhook_token]
    end
  end
end
