module Copilot
  class DisconnectCommand
    ALREADY_DISCONNECTED = [400, 404].freeze
    STATE = %w[connection_status_type connection_changed_at connection_lost_at].freeze

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
      @account = tenant.evolution_account
    end

    def call
      return if account&.instance_token.blank?

      close
      disconnect
    rescue Whatsapp::Error
      restore
      raise
    end

    private

    attr_reader :tenant, :account, :previous_state, :reported_at

    def close
      account.with_lock do
        @previous_state = account.attributes.slice(*STATE)
        @reported_at = account.connection_reported_at
        changed_at = account.connection_closed? ? account.connection_changed_at : Time.current
        account.update!(connection_status_type: :closed, connection_changed_at: changed_at, connection_lost_at: nil)
      end
    end

    def disconnect
      Whatsapp::Adapter.for(tenant, provider: Whatsapp::Adapter::EVOLUTION).disconnect
    rescue Whatsapp::RequestError => e
      raise unless ALREADY_DISCONNECTED.include?(e.status)
    end

    def restore
      account.with_lock { account.update!(previous_state) if account.connection_reported_at == reported_at }
    end
  end
end
