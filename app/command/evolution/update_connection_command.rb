module Evolution
  class UpdateConnectionCommand
    RECONNECTION_TOLERANCE = 5.minutes

    class << self
      def call(account, payload)
        new(account, payload).call
      end
    end

    def initialize(account, payload)
      @account = account
      @update = ConnectionUpdate.cast(payload)
    end

    def call
      closed = account.with_lock { apply unless outdated? }
      NotifyDisconnectionCommand.call(account, reason: update.reason) if closed

      account
    end

    private

    attr_reader :account, :update

    def outdated?
      update.reported_at && account.connection_reported_at && update.reported_at < account.connection_reported_at
    end

    def apply
      connected = account.connection_open? || account.connection_lost_at.present?
      dropped = account.connection_open? && update.status == :connecting
      account.update!(**attributes, connection_lost_at: lost_at(dropped))
      CheckReconnectionJob.set(wait: RECONNECTION_TOLERANCE).perform_later(account, account.connection_lost_at) if dropped

      connected && update.status == :closed
    end

    def attributes
      changed_at = account.connection_status_type == update.status.to_s ? account.connection_changed_at : Time.current

      { connection_status_type: update.status, connection_changed_at: changed_at, connection_reported_at: update.reported_at || account.connection_reported_at }
    end

    def lost_at(dropped)
      return Time.current.floor(6) if dropped

      account.connection_lost_at if update.status == :connecting
    end
  end
end
