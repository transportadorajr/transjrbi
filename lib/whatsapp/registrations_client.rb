module Whatsapp
  class RegistrationsClient < BaseClient
    CLIENTS_PATH = '/clients'.freeze
    NOT_FOUND = 404

    class << self
      def for(tenant)
        new(api_token: Whatsapp.admin_token(tenant), url: Whatsapp.url(tenant), webhook_token: Whatsapp.webhook_token(tenant))
      end
    end

    def initialize(api_token:, url:, webhook_token: nil)
      super(api_token:, url:)
      @webhook_token = webhook_token
    end

    def create(name:, webhook_url:)
      Registration.cast(request(Net::HTTP::Post, CLIENTS_PATH, body: Entity.serialize(Registration.new(name:, webhook_url:, webhook_token:)),
                                                               response_secret: 'apiToken'))
    end

    def delete(external_id)
      request(Net::HTTP::Delete, "#{CLIENTS_PATH}/#{external_id}")
    rescue RequestError => e
      raise unless e.status == NOT_FOUND
    end

    private

    attr_reader :webhook_token

    def secrets
      [api_token, webhook_token]
    end
  end
end
