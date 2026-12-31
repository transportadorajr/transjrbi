module Evolution
  class ChangeDefaultInstanceCommand
    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def call
      instance.tenant.with_lock do
        instance.reload
        next instance if instance.default?
        next refuse unless instance.activated? && instance.mode_copilot?

        replace_default
      end
    end

    private

    attr_reader :instance

    def refuse
      instance.errors.add(:base, :default_not_allowed)
      nil
    end

    def replace_default
      Instance.default_for(instance.tenant)&.update!(default: false)
      instance.update!(default: true)

      instance
    end
  end
end
