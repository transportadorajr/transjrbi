module Evolution
  class DeactivateInstanceCommand
    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def call
      if instance.default?
        instance.errors.add(:base, :default_deactivation)
        return
      end

      Copilot::DisconnectCommand.call(instance)
      instance.with_lock { instance.update!(activated: false, health_failed_at: nil, health_notified_at: nil) }

      instance
    end

    private

    attr_reader :instance
  end
end
