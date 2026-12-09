class ExportBillingsController < BaseController
  has_scope :by_issued_start, as: :start_date
  has_scope :by_issued_end, as: :end_date

  def show
    authorize!(:read, :export_billing)

    @dashboard = Dashboard::ExportBilling.new(apply_scopes(current_tenant.billable_freights.export_billings))
    @totals = @dashboard.totals
    @month_rows = listing_page(@dashboard.month_rows, param_name: :months_page)
    @documents = listing_page(apply_sort(@dashboard.listed_documents, Atua::TransportDocument.arel_table[:issued_at].desc, id: :desc),
                              param_name: :documents_page)
  end
end
