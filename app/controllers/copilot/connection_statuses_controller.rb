module Copilot
  class ConnectionStatusesController < BaseController
    def show
      authorize!(:read, :copilot_connection)
      no_store

      @instance = current_tenant.evolution_instances.activated.find(params.expect(:number_id))
      return unless current_tenant.evolution_account&.configured?

      @connection = CheckConnectionCommand.call(@instance, qr_code: can?(:update, :copilot_connection))
    rescue Whatsapp::Error => e
      Rails.error.report(e)
    end
  end
end
