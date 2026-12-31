module Evolution
  class CheckHealthCommand
    TOLERANCE = 4.minutes
    SETTLING_PERIOD = 1.minute

    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
      @checked_at = Time.current
    end

    def call
      return unless instance.provisioned?

      status = adapter.connection.status
      recover
      fix_connection(status)
    rescue Whatsapp::RequestError => e
      NotifyUnavailabilityCommand.call(instance, reason: e.message) if register_failure
    end

    private

    attr_reader :instance, :checked_at

    def adapter
      Whatsapp::Adapter.for(instance)
    end

    def recover
      instance.update!(health_failed_at: nil, health_notified_at: nil) if instance.health_failed_at
    end

    def register_failure
      instance.with_lock do
        instance.health_failed_at ||= checked_at
        notify = instance.health_notified_at.nil? && instance.health_failed_at <= TOLERANCE.before(checked_at)
        instance.health_notified_at = checked_at if notify
        instance.save!

        notify
      end
    end

    def fix_connection(status)
      instance.reload
      return if status == recorded_status || recently_changed?

      UpdateConnectionCommand.call(instance, Entity.serialize(ConnectionUpdate.new(state: status, reported_at: checked_at)))
    end

    def recorded_status
      instance.connection_status_type&.to_sym || :closed
    end

    def recently_changed?
      instance.connection_changed_at.present? && instance.connection_changed_at > SETTLING_PERIOD.before(checked_at)
    end
  end
end
