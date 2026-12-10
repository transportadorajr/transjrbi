class FreightSplitSummariesController < BaseController
  def show
    authorize!(:read, :freight_split_summary)

    @month = Dashboard::FreightSplitSummary.month(params[:month])
    @dashboard = Dashboard::FreightSplitSummary.new(month_documents)
    @totals = @dashboard.totals
    @comparison = Dashboard::FreightSplitComparison.new(month: @month, current: month_documents, previous: month_documents(@month.prev_month))
    @documents = listing_page(apply_sort(@dashboard.document_rows, Atua::TransportDocument.arel_table[:issued_at].desc, id: :desc),
                              param_name: :documents_page)
  end

  private

  def month_documents(month = @month)
    current_tenant.atua_transport_documents.export_split_documents.by_period(month, month.end_of_month)
  end
end
