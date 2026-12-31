module Evolution
  class UpdateConnectionCommand
    RECONNECTION_TOLERANCE = 5.minutes

    class << self
      def call(instance, payload)
        new(instance, payload).call
      end
    end

    def initialize(instance, payload)
      @instance = instance
      @update = ConnectionUpdate.cast(payload)
    end

    def call
      closed = instance.with_lock { apply unless outdated? }
      NotifyDisconnectionCommand.call(instance, reason: update.reason) if closed

      instance
    end

    private

    attr_reader :instance, :update

    def outdated?
      update.reported_at && instance.connection_reported_at && update.reported_at < instance.connection_reported_at
    end

    def apply
      connected = instance.connection_open? || instance.connection_lost_at.present?
      dropped = instance.connection_open? && update.status == :connecting
      instance.update!(**attributes, connection_lost_at: lost_at(dropped))
      CheckReconnectionJob.set(wait: RECONNECTION_TOLERANCE).perform_later(instance, instance.connection_lost_at) if dropped

      connected && update.status == :closed
    end

    def attributes
      changed_at = instance.connection_status_type == update.status.to_s ? instance.connection_changed_at : Time.current

      { connection_status_type: update.status, connection_changed_at: changed_at, connection_reported_at: update.reported_at || instance.connection_reported_at }
    end

    def lost_at(dropped)
      return Time.current.floor(6) if dropped

      instance.connection_lost_at if update.status == :connecting
    end
  end
end
