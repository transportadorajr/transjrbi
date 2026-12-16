module Whatsapp
  class CheckConnectionCommand
    Result = Data.define(:status, :qr_code)

    class << self
      def call(device)
        new(device).call
      end
    end

    def initialize(device)
      @client = Client.for(device.tenant, device:)
    end

    def call
      connection = client.connection

      Result.new(status: connection.status, qr_code: connection.qr? ? client.qr_code.code : nil)
    end

    private

    attr_reader :client
  end
end
