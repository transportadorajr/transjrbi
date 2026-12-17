class FleetProductivitiesController < BaseController
  LEGS_FRAME_ID = 'fleet_productivity_route_legs'.freeze

  before_action :load_dashboard

  def show
    load_rankings
    @customer_groups = current_tenant.customer_groups.activated.order(:name)

    respond_with_listing(pdf: false, xlsx: -> { helpers.fleet_productivity_xlsx_sheets(@dashboard) })
  end

  def legs
    @route = @dashboard.route_for(params[:key])
    return redirect_to(fleet_productivity_path(filter_params), alert: t('.route_not_found')) unless @route

    @legs = listing_page(@dashboard.legs_for(@route.key), param_name: :legs_page)

    respond_to do |format|
      format.turbo_stream
      format.html { render partial: 'legs_table', locals: { route: @route, legs: @legs } }
    end
  end

  private

  def load_dashboard
    authorize!(:read, :fleet_productivity)

    @filter_form = FleetProductivityFilterForm.new(filter_params)
    return redirect_to(fleet_productivity_path, alert: @filter_form.errors.full_messages.to_sentence) if @filter_form.invalid?

    @dashboard = Dashboard::FleetProductivity.new(@filter_form.apply(current_tenant.empty_legs.of_own_fleet(current_tenant.own_fleet)),
                                                  macro_regions: current_tenant.macro_regions.activated.preload(:cities))
  end

  def load_rankings
    @empty_routes = listing_page(@dashboard.routes, param_name: :empty_routes_page)
    @empty_regions = listing_page(@dashboard.unloading_regions, param_name: :empty_regions_page)
  end

  def filter_params
    params.permit(:start_date, :end_date, :plate, :customer_group_id)
  end
end
