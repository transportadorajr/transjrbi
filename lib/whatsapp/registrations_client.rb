module Whatsapp
  class RegistrationsClient < BaseClient
    CLIENTS_PATH = '/clients'.freeze
    NOT_FOUND = 404

    def initialize(api_token: Whatsapp.admin_token, **)
      super
    end

    def create(name:, webhook_url:, webhook_token: Whatsapp.webhook_token)
      @webhook_token = webhook_token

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
