module Whatsapp
  class DisconnectDeviceCommand
    class << self
      def call(device)
        new(device).call
      end
    end

    def initialize(device)
      @device = device
    end

    def call
      return device unless device.registered?

      Adapter.for(device.tenant, device:).unregister_device(device.external_id)
      device.update!(external_id: nil, api_token: nil)

      device
    end

    private

    attr_reader :device
  end
end
