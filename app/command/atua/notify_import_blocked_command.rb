module Atua
  class NotifyImportBlockedCommand
    THROTTLE_PERIOD = 1.hour

    class << self
      def call(tenant_id, error:)
        new(tenant_id, error:).call
      end
    end

    def initialize(tenant_id, error:)
      @tenant_id = tenant_id
      @error = error
    end

    def call
      return unless Discord.enabled? && first_occurrence?

      blocked = ImportBlockedError.new(message)
      blocked.set_backtrace(error.backtrace || caller)
      Discord::NotifyErrorCommand.call(blocked, handled: false, context: { tenant_id: }, source: NotifyImportFailureCommand::SOURCE)

      blocked
    end

    private

    attr_reader :tenant_id, :error

    def message
      I18n.t('atua.errors.import_blocked', tenant: Tenant.find_by(id: tenant_id)&.trade_name || tenant_id, reason: error.message)
    end

    def first_occurrence?
      Rails.cache.write(throttle_key, true, unless_exist: true, expires_in: THROTTLE_PERIOD)
    end

    def throttle_key
      "atua/import_blocked/#{Digest::SHA256.hexdigest([tenant_id, error.class.name, error.message].join(':'))}"
    end
  end
end
