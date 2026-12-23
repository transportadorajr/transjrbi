module Evolution
  class NotifyUnavailabilityCommand
    SOURCE = 'evolution.health'.freeze

    class << self
      def call(account, reason:)
        new(account, reason:).call
      end
    end

    def initialize(account, reason:)
      @account = account
      @reason = reason
    end

    def call
      failure = UnhealthyError.new(message)
      failure.set_backtrace(caller)

      Rails.logger.error("[Evolution] #{failure.message}")
      Discord::NotifyErrorCommand.call(failure, handled: false, context: { tenant_id: account.tenant_id }, source: SOURCE) if Discord.enabled?

      failure
    end

    private

    attr_reader :account, :reason

    def message
      I18n.t(
        'evolution.errors.unhealthy',
        instance: account.instance_name, tenant: account.tenant.trade_name, since: I18n.l(account.health_failed_at, format: :short), reason:,
      )
    end
  end
end
