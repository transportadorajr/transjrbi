module Copilot
  class StartConnectionCommand
    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      Evolution::ProvisionInstanceCommand.call(tenant)

      Whatsapp::Adapter.for(tenant).qr_code
    end

    private

    attr_reader :tenant
  end
end
