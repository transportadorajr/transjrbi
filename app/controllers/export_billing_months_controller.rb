class ExportBillingMonthsController < BaseController
  has_scope :by_issued_start, as: :start_date
  has_scope :by_issued_end, as: :end_date

  def show
    authorize!(:read, :export_billing)

    @month = Date.strptime(params[:month], '%Y-%m')
    @dashboard = Dashboard::ExportBilling.new(month_documents)
    @totals = @dashboard.totals
    @customer_rows = listing_page(@dashboard.customer_rows(sort: params[:sort], direction: params[:direction]))
  end

  private

  def month_documents
    apply_scopes(current_tenant.billable_freights.export_billings).by_period(@month, @month.end_of_month)
  end
end
