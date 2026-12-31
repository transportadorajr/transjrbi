module Copilot
  class StartConnectionCommand
    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def call
      Evolution::ProvisionInstanceCommand.call(instance)

      Whatsapp::Adapter.for(instance).qr_code
    end

    private

    attr_reader :instance
  end
end
