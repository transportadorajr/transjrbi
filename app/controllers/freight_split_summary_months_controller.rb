class FreightSplitSummaryMonthsController < BaseController
  has_scope :by_issued_start, as: :start_date
  has_scope :by_issued_end, as: :end_date

  def show
    authorize!(:read, :freight_split_summary)

    @month = Date.strptime(params[:month], '%Y-%m')
    @dashboard = Dashboard::FreightSplitMonth.new(month_documents, rules:)
    @totals = @dashboard.totals
    @customer_rows = listing_page(@dashboard.customer_rows(sort: params[:customers_sort], direction: params[:customers_direction]),
                                  param_name: :customers_page)
    @documents = listing_page(apply_sort(@dashboard.unsplit_documents, Atua::TransportDocument.arel_table[:issued_at].desc, id: :desc),
                              param_name: :documents_page)
  end

  private

  def rules
    @rules ||= current_tenant.freight_split_rules.activated.to_a
  end

  def month_documents
    candidates = current_tenant.atua_transport_documents.export_split_month_candidates(rules.map(&:customer_group_id).uniq)

    apply_scopes(candidates).by_period(@month, @month.end_of_month)
  end
end
