module Whatsapp
  class Adapter
    RIVER_WHATSAPP = :river_whatsapp

    delegate :connection, :qr_code, to: :messaging_client

    class << self
      def for(tenant, device: nil)
        new(tenant: device&.tenant || tenant, device:)
      end
    end

    def initialize(tenant:, device: nil)
      @tenant = tenant
      @device = device
    end

    def provider
      RIVER_WHATSAPP
    end

    def send_message(phone:, text:)
      messaging_client.send_message(phone:, text:)
    end

    def register_device(name:, webhook_url:)
      registrations_client.create(name:, webhook_url:)
    end

    def unregister_device(external_id)
      registrations_client.delete(external_id)
    end

    private

    attr_reader :tenant, :device

    def messaging_client
      @messaging_client ||= RiverWhatsapp::Client.for(tenant, device:)
    end

    def registrations_client
      @registrations_client ||= RiverWhatsapp::RegistrationsClient.for(tenant)
    end
  end
end
