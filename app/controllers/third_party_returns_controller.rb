class ThirdPartyReturnsController < BaseController
  def show
    authorize!(:read, :third_party_return)

    @filter_form = ThirdPartyReturnFilterForm.new(filter_params)
    return redirect_to(third_party_return_path, alert: @filter_form.errors.full_messages.to_sentence) if @filter_form.invalid?

    @dashboard = Dashboard::ThirdPartyReturn.new(current_tenant.billable_freights,
                                                 customer_groups: current_tenant.customer_groups.where(name: Dashboard::ThirdPartyReturn::CUSTOMER_GROUP_NAMES),
                                                 vehicle_ownership: VehicleOwnership.for(current_tenant), period: @filter_form.period)
    @rows = listing_page(@dashboard.sorted_rows(params[:sort], params[:direction]), param_name: :vehicles_page)
    @documents = listing_page(@dashboard.documents_list, param_name: :documents_page)

    respond_with_listing(pdf: false, xlsx: -> { helpers.third_party_return_xlsx_sheets(@rows, @documents) })
  end

  private

  def filter_params
    params.permit(:start_date, :end_date)
  end
end
