module Evolution
  class CheckHealthCommand
    TOLERANCE = 4.minutes
    SETTLING_PERIOD = 1.minute

    class << self
      def call(account)
        new(account).call
      end
    end

    def initialize(account)
      @account = account
      @checked_at = Time.current
    end

    def call
      return unless account.configured? && account.instance_token.present?

      status = adapter.connection.status
      recover
      fix_connection(status)
    rescue Whatsapp::RequestError => e
      NotifyUnavailabilityCommand.call(account, reason: e.message) if register_failure
    end

    private

    attr_reader :account, :checked_at

    def adapter
      Whatsapp::Adapter.for(account.tenant, provider: Whatsapp::Adapter::EVOLUTION)
    end

    def recover
      account.update!(health_failed_at: nil, health_notified_at: nil) if account.health_failed_at
    end

    def register_failure
      account.with_lock do
        account.health_failed_at ||= checked_at
        notify = account.health_notified_at.nil? && account.health_failed_at <= TOLERANCE.before(checked_at)
        account.health_notified_at = checked_at if notify
        account.save!

        notify
      end
    end

    def fix_connection(status)
      account.reload
      return if status == recorded_status || recently_changed?

      UpdateConnectionCommand.call(account, Entity.serialize(ConnectionUpdate.new(state: status, reported_at: checked_at)))
    end

    def recorded_status
      account.connection_status_type&.to_sym || :closed
    end

    def recently_changed?
      account.connection_changed_at.present? && account.connection_changed_at > SETTLING_PERIOD.before(checked_at)
    end
  end
end
