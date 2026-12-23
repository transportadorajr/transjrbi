module Copilot
  class MetricsController < BaseController
    def show
      authorize!(:read, :copilot_metrics)

      @filter_form = MetricsFilterForm.new(filter_params)
      return redirect_to(copilot_metrics_path, alert: @filter_form.errors.full_messages.to_sentence) if @filter_form.invalid?

      @dashboard = Dashboard::Copilot.new(current_tenant.copilot_messages, period: @filter_form.period, account: current_tenant.open_ai_account)
      @questions = listing_page(@dashboard.sorted_questions(params[:sort], params[:direction]))
    end

    private

    def filter_params
      params.permit(:start_date, :end_date)
    end
  end
end
