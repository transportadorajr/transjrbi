module Whatsapp
  class CheckConnectionCommand
    Result = Data.define(:status, :qr_code)

    class << self
      def call(device)
        new(device).call
      end
    end

    def initialize(device)
      @adapter = Adapter.for(device.tenant, device:)
    end

    def call
      connection = adapter.connection

      Result.new(status: connection.status, qr_code: connection.qr? ? adapter.qr_code.code : nil)
    end

    private

    attr_reader :adapter
  end
end
