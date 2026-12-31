module Copilot
  class ConnectionsController < BaseController
    def show
      authorize!(:read, :copilot_connection)

      @account = current_tenant.evolution_account
    end

    def create
      authorize!(:update, :copilot_connection)

      StartConnectionCommand.call(Evolution::Instance.default_for(current_tenant))

      redirect_to copilot_connection_path, status: :see_other
    rescue Whatsapp::ConfigurationError => e
      redirect_to copilot_connection_path, alert: e.message, status: :see_other
    rescue Whatsapp::Error => e
      Rails.error.report(e)

      redirect_to copilot_connection_path, alert: t('.failure'), status: :see_other
    end

    def destroy
      authorize!(:update, :copilot_connection)

      DisconnectCommand.call(Evolution::Instance.default_for(current_tenant))

      redirect_to copilot_connection_path, notice: t('.success'), status: :see_other
    rescue Whatsapp::ConfigurationError => e
      redirect_to copilot_connection_path, alert: e.message, status: :see_other
    rescue Whatsapp::Error => e
      Rails.error.report(e)

      redirect_to copilot_connection_path, alert: t('.failure'), status: :see_other
    end
  end
end
