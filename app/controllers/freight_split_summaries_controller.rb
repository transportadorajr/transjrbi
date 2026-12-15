class FreightSplitSummariesController < BaseController
  def show
    authorize!(:read, :freight_split_summary)

    @month = Dashboard::FreightSplitSummary.month(params[:month])
    @dashboard = Dashboard::FreightSplitSummary.new(month_documents)
    @totals = @dashboard.totals
    @customer_rows = @dashboard.customer_rows
    @split_rules = month_rules
    @comparison = Dashboard::FreightSplitComparison.new(month: @month, current: month_documents, previous: month_documents(@month.prev_month))
    @documents = listing_page(apply_sort(@dashboard.document_rows, Atua::TransportDocument.arel_table[:issued_at].desc, id: :desc),
                              param_name: :documents_page)
  end

  private

  def month_rules
    current_tenant.freight_split_rules.activated.group_by(&:series_key).values
      .map { |rules| TonnageRate.for_month(rules, @month) }.sort_by(&:name)
  end

  def month_documents(month = @month)
    current_tenant.atua_transport_documents.export_split_documents.by_period(month, month.end_of_month)
  end
end
