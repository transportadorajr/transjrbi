class ComponentChangeAlertsController < BaseController
  include MaintenanceFeature

  has_scope :by_plate, as: :plate

  def index
    authorize!(:read, :component_change_alerts)

    redirect_to component_change_alert_path(index_component_type, request.query_parameters.except('component_type'))
  end

  def show
    authorize!(:read, :component_change_alerts)

    @component_type = params.expect(:component_type).to_sym
    alerts = Dashboard::ComponentChangeAlerts.new(tenant: current_tenant, vehicles: apply_scopes(current_tenant.atua_vehicles.active.own_tractors.with_component_changes),
                                                  component_type: @component_type)
    @counts = alerts.counts
    @rows = listing_page(alerts.with_band(params[:band]))

    respond_with_listing(pdf: false, xlsx: -> { helpers.component_change_alerts_xlsx_sheet(@rows, @component_type) })
  end

  private

  def index_component_type
    component_type = params[:component_type].to_s.to_sym

    VehicleComponentChange::COMPONENTS.include?(component_type) ? component_type : VehicleComponentChange::COMPONENTS.first
  end

  def listing_title
    t(@component_type, scope: 'component_change_alerts.show.titles')
  end
end
