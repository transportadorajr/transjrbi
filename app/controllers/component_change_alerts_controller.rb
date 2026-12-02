class ComponentChangeAlertsController < BaseController
  include MaintenanceFeature

  has_scope :by_plate, as: :plate

  def index
    authorize!(:read, :component_change_alerts)

    alerts = Dashboard::ComponentChangeAlerts.new(tenant: current_tenant, vehicles: apply_scopes(current_tenant.atua_vehicles.active.own_tractors),
                                                  component_type: params[:component_type])
    @counts = alerts.counts
    @rows = listing_page(alerts.with_band(params[:band]))

    respond_with_listing(pdf: false, xlsx: -> { helpers.component_change_alerts_xlsx_sheet(@rows) })
  end
end
