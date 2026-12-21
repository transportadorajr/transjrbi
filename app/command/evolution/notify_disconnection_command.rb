module Evolution
  class NotifyDisconnectionCommand
    SOURCE = 'evolution.connection'.freeze

    class << self
      def call(account, reason: nil)
        new(account, reason:).call
      end
    end

    def initialize(account, reason: nil)
      @account = account
      @reason = reason
    end

    def call
      failure = DisconnectedError.new(message)
      failure.set_backtrace(caller)

      Rails.logger.error("[Evolution] #{failure.message}")
      Discord::NotifyErrorCommand.call(failure, handled: false, context: { tenant_id: account.tenant_id }, source: SOURCE) if Discord.enabled?

      failure
    end

    private

    attr_reader :account, :reason

    def message
      names = { instance: account.instance_name, tenant: account.tenant.trade_name }
      return I18n.t('evolution.errors.connection_closed', **names, reason: reason.presence || '-') if account.connection_closed?

      I18n.t('evolution.errors.still_reconnecting', **names, since: I18n.l(account.connection_lost_at, format: :short))
    end
  end
end
