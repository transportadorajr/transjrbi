module Evolution
  class NotifyDisconnectionCommand
    SOURCE = 'evolution.connection'.freeze

    class << self
      def call(instance, reason: nil)
        new(instance, reason:).call
      end
    end

    def initialize(instance, reason: nil)
      @instance = instance
      @reason = reason
    end

    def call
      failure = DisconnectedError.new(message)
      failure.set_backtrace(caller)

      Rails.logger.error("[Evolution] #{failure.message}")
      Discord::NotifyErrorCommand.call(failure, handled: false, context: { tenant_id: instance.tenant_id }, source: SOURCE) if Discord.enabled?

      failure
    end

    private

    attr_reader :instance, :reason

    def message
      names = { number: instance.name, instance: instance.instance_name, tenant: instance.tenant.trade_name }
      return I18n.t('evolution.errors.connection_closed', **names, reason: reason.presence || '-') if instance.connection_closed?

      I18n.t('evolution.errors.still_reconnecting', **names, since: I18n.l(instance.connection_lost_at, format: :short))
    end
  end
end
