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
      Message.create_or_find_by!(device:, sender: incoming_message.sender, external_id: incoming_message.external_id) do |message|
        message.assign_attributes(
          phone: incoming_message.phone,
          sender_name: incoming_message.sender_name,
          content_type: incoming_message.content_type,
          body: incoming_message.body,
          sent_at: incoming_message.sent_at || Time.current,
        )
      end
    end

    private

    attr_reader :incoming_message

    def device
      Device.find_by(external_id: incoming_message.client_id) if incoming_message.client_id.present?
    end
  end
end
