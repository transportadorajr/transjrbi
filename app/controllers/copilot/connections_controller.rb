module Copilot
  class ConnectionsController < BaseController
    before_action :set_instance

    def show
      authorize!(:read, :copilot_connection)

      @account = current_tenant.evolution_account
    end

    def create
      authorize!(:update, :copilot_connection)

      StartConnectionCommand.call(@instance)

      redirect_to copilot_number_connection_path(@instance), status: :see_other
    rescue Whatsapp::ConfigurationError => e
      redirect_to copilot_number_connection_path(@instance), alert: e.message, status: :see_other
    rescue Whatsapp::Error => e
      Rails.error.report(e)

      redirect_to copilot_number_connection_path(@instance), alert: t('.failure'), status: :see_other
    end

    def destroy
      authorize!(:update, :copilot_connection)

      DisconnectCommand.call(@instance)

      redirect_to copilot_number_connection_path(@instance), notice: t('.success'), status: :see_other
    rescue Whatsapp::ConfigurationError => e
      redirect_to copilot_number_connection_path(@instance), alert: e.message, status: :see_other
    rescue Whatsapp::Error => e
      Rails.error.report(e)

      redirect_to copilot_number_connection_path(@instance), alert: t('.failure'), status: :see_other
    end

    private

    def set_instance
      @instance = current_tenant.evolution_instances.activated.find(params.expect(:number_id))
    end
  end
end
