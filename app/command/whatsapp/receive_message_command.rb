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
      Message.transaction do
        message = adapter.receive_message(incoming_message)
        EchoMessageCommand.call(message) if message.previously_new_record?

        message
      end
    end

    private

    attr_reader :incoming_message

    def adapter
      Adapter.for(tenant, device:, provider: incoming_message.provider || Adapter::RIVER_WHATSAPP)
    end

    def device
      @device ||= Device.find_by(external_id: incoming_message.client_id) if incoming_message.client_id.present?
    end

    def tenant
      Tenant.find_by(id: incoming_message.tenant_id) if incoming_message.tenant_id
    end
  end
end
