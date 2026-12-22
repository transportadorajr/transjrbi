module Copilot
  class CheckConnectionCommand
    NOT_FOUND = 404

    Result = Data.define(:status, :qr_code, :since)

    class << self
      def call(tenant, qr_code: false)
        new(tenant, qr_code:).call
      end
    end

    def initialize(tenant, qr_code: false)
      @account = tenant.evolution_account
      @adapter = Whatsapp::Adapter.for(tenant, provider: Whatsapp::Adapter::EVOLUTION)
      @with_qr_code = qr_code
    end

    def call
      Result.new(status:, qr_code:, since:)
    end

    private

    attr_reader :account, :adapter, :with_qr_code

    def status
      @status ||= reconnecting? ? :reconnecting : provider_status
    end

    def reconnecting?
      provider_status == :connecting && account.connection_lost_at.present?
    end

    def provider_status
      @provider_status ||= account.instance_token.present? ? adapter.connection.status : :closed
    rescue Whatsapp::RequestError => e
      raise unless e.status == NOT_FOUND

      @provider_status = :closed
    end

    def qr_code
      adapter.qr_code.code if with_qr_code && status == :connecting
    end

    def since
      account.connection_changed_at if account.connection_status_type == provider_status.to_s
    end
  end
end
