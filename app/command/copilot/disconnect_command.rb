module Copilot
  class DisconnectCommand
    ALREADY_DISCONNECTED = [400, 404].freeze
    STATE = %w[connection_status_type connection_changed_at connection_lost_at].freeze

    class << self
      def call(instance)
        new(instance).call
      end
    end

    def initialize(instance)
      @instance = instance
    end

    def call
      return if instance&.instance_token.blank?

      close
      disconnect
    rescue Whatsapp::Error
      restore
      raise
    end

    private

    attr_reader :instance, :previous_state, :reported_at

    def close
      instance.with_lock do
        @previous_state = instance.attributes.slice(*STATE)
        @reported_at = instance.connection_reported_at
        changed_at = instance.connection_closed? ? instance.connection_changed_at : Time.current
        instance.update!(connection_status_type: :closed, connection_changed_at: changed_at, connection_lost_at: nil)
      end
    end

    def disconnect
      Whatsapp::Adapter.for(instance).disconnect
    rescue Whatsapp::RequestError => e
      raise unless ALREADY_DISCONNECTED.include?(e.status)
    end

    def restore
      instance.with_lock { instance.update!(previous_state) if instance.connection_reported_at == reported_at }
    end
  end
end
