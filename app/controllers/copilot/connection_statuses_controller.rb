module Copilot
  class ConnectionStatusesController < BaseController
    def show
      authorize!(:read, :copilot_connection)
      no_store

      return unless current_tenant.evolution_account&.configured?

      @connection = CheckConnectionCommand.call(Evolution::Instance.default_for(current_tenant), qr_code: can?(:update, :copilot_connection))
    rescue Whatsapp::Error => e
      Rails.error.report(e)
    end
  end
end
