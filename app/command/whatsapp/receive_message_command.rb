module Whatsapp
  class ReceiveMessageCommand
    class << self
      def call(payload)
        new(payload).call
      end
    end

    def initialize(payload)
      @incoming_message = IncomingMessage.cast(payload)
    end

    def call
      Adapter.for(tenant, device:, provider: Adapter::RIVER_WHATSAPP).receive_message(incoming_message)
    end

    private

    attr_reader :incoming_message

    def device
      @device ||= Device.find_by(external_id: incoming_message.client_id) if incoming_message.client_id.present?
    end

    def tenant
      Tenant.find_by(id: incoming_message.tenant_id) if incoming_message.tenant_id
    end
  end
end
