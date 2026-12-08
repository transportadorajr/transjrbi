class FreightSplitSummariesController < BaseController
  has_scope :by_period_start, as: :start_date
  has_scope :by_period_end, as: :end_date

  def show
    authorize!(:read, :freight_split_summary)

    @dashboard = Dashboard::FreightSplitSummary.new(apply_scopes(current_tenant.freight_splits))
    @totals = @dashboard.totals
    @month_rows = listing_page(@dashboard.month_rows, param_name: :months_page)
    @freight_splits = listing_page(apply_sort(@dashboard.documents, Atua::TransportDocument.arel_table[:issued_at].desc, id: :desc),
                                   param_name: :documents_page)
  end
end
