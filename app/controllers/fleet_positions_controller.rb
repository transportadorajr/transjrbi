class FleetPositionsController < BaseController
  def index
    authorize!(:read, :cargo_shipments)

    @filter_form = FleetPositionFilterForm.new(filter_params)
    rows = @filter_form.apply(Dashboard::FleetPositions.new(tenant: current_tenant).rows)

    @counts = Dashboard::FleetPositions.counts(rows)
    @macro_regions = current_tenant.macro_regions.activated.order(:name)
    @truck_groups = current_tenant.truck_groups.activated.order(:name)
    @trucks = listing_page(Dashboard::FleetPositions.sorted(rows, params[:sort], params[:direction]))

    respond_with_listing(pdf: false, xlsx: -> { helpers.fleet_positions_xlsx_sheet(@trucks) })
  end

  private

  def filter_params
    params.permit(:search, :shipment, :situation, :macro_region_id, :truck_group_id)
  end
end
