class TruckDestinationsController < BaseController
  def index
    authorize!(:read, :cargo_shipments)

    @filter_form = TruckDestinationFilterForm.new(filter_params)
    return redirect_to(truck_destinations_path, alert: @filter_form.errors.full_messages.to_sentence) if @filter_form.invalid?

    @destinations = Dashboard::TruckDestinations.new(tenant: current_tenant, period: @filter_form.period, truck_group_id: @filter_form.truck_group_id)
    @truck_groups = current_tenant.truck_groups.activated.order(:name)
    @trucks = listing_page(sorted_trucks(@destinations.rows, :sort, :direction))
    @undated_trucks = listing_page(sorted_trucks(@destinations.undated_rows, :undated_sort, :undated_direction), param_name: :undated_page)

    respond_with_listing(pdf: false, xlsx: -> { helpers.truck_destinations_xlsx_sheet(@trucks + @undated_trucks) })
  end

  private

  def sorted_trucks(rows, sort_key, direction_key)
    Dashboard::TruckDestinations.sorted(@filter_form.in_region(rows), params[sort_key], params[direction_key])
  end

  def filter_params
    params.permit(:start_date, :end_date, :region, :truck_group_id)
  end
end
