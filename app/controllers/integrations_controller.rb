class IntegrationsController < BaseController
  def index
    authorize!(:read, :integrations)

    @integrations = Integration.all_for(current_tenant)
  end
end
