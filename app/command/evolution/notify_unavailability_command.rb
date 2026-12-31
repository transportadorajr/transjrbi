module Evolution
  class NotifyUnavailabilityCommand
    SOURCE = 'evolution.health'.freeze

    class << self
      def call(instance, reason:)
        new(instance, reason:).call
      end
    end

    def initialize(instance, reason:)
      @instance = instance
      @reason = reason
    end

    def call
      failure = UnhealthyError.new(message)
      failure.set_backtrace(caller)

      Rails.logger.error("[Evolution] #{failure.message}")
      Discord::NotifyErrorCommand.call(failure, handled: false, context: { tenant_id: instance.tenant_id }, source: SOURCE) if Discord.enabled?

      failure
    end

    private

    attr_reader :instance, :reason

    def message
      I18n.t(
        'evolution.errors.unhealthy',
        number: instance.name, instance: instance.instance_name, tenant: instance.tenant.trade_name,
        since: I18n.l(instance.health_failed_at, format: :short), reason:
      )
    end
  end
end
