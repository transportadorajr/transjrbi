module CopilotMetricsHelper
  include ChartsHelper

  PHONE_HIDDEN_SORT_COLUMNS = %i[not_found_count].freeze

  def copilot_metrics_period_label(filter_form)
    t('copilot.metrics.show.period', from: l(filter_form.start_date), to: l(filter_form.end_date))
  end

  def copilot_metrics_period_presets
    Copilot::MetricsFilterForm::PERIOD_PRESETS
  end

  def copilot_metrics_period_preset_link(preset, filter_form)
    period = Copilot::MetricsFilterForm.preset_period(preset)
    variation = period == filter_form.period ? 'btn-primary' : 'btn-outline-secondary'
    query = request.query_parameters.symbolize_keys.slice(:sort, :direction)

    link_to t(preset, scope: 'copilot.metrics.period_presets'), copilot_metrics_path(**query, start_date: period.first, end_date: period.last),
            class: "btn btn-sm #{variation}"
  end

  def copilot_metrics_sortable_header(column, **)
    sortable_header(t(column, scope: 'copilot.metrics.columns'), column, first_direction: column == :question ? :asc : :desc,
                                                                         anchor: 'copilot_metrics_questions', **)
  end

  def copilot_metrics_sort_columns
    PHONE_HIDDEN_SORT_COLUMNS.map { |column| [t(column, scope: 'copilot.metrics.columns'), column, :desc] }
  end

  def copilot_metrics_cards(dashboard)
    col_class = 'col-6 col-md-4 col-xl'
    cards = [counter_card(:dark, t('copilot.metrics.show.messages'), number_with_delimiter(dashboard.messages_count), col_class:, icon: :'chat-dots'),
             counter_card(:warning, t('copilot.metrics.show.not_found_rate'), copilot_metrics_rate(dashboard.not_found_rate), col_class:),
             counter_card(:danger, t('copilot.metrics.show.errors'), number_with_delimiter(dashboard.errors_count), col_class:),
             counter_card(:cyan, t('copilot.metrics.show.tokens'), number_with_delimiter(dashboard.total_tokens), col_class:, icon: :cpu)]
    cards << counter_card(:primary, t('copilot.metrics.show.cost'), copilot_metrics_cost(dashboard), col_class:) if dashboard.cost

    safe_join(cards)
  end

  def copilot_metrics_cost_note(dashboard)
    tokens = t('copilot.metrics.show.tokens_detail', input: number_with_delimiter(dashboard.input_tokens),
                                                     output: number_with_delimiter(dashboard.output_tokens))
    note = t(dashboard.cost ? 'cost_estimate' : 'cost_missing', scope: 'copilot.metrics.show')

    tag.p(safe_join([tokens, note, copilot_metrics_prices_link(dashboard)].compact, ' '), class: 'small text-body-secondary mb-4', id: 'copilot_metrics_cost_note')
  end

  def copilot_metrics_daily_chart(dashboard)
    data = dashboard.daily_data.transform_keys { |date| l(date, format: :chart_week) }

    column_chart(copilot_metrics_series(data), height: CHART_HEIGHT, legend: false, thousands: t('number.format.delimiter'),
                                               library: chart_bar_library(:x).deep_merge(scales: { x: { ticks: { autoSkip: true, maxRotation: 0 } },
                                                                                                   y: { ticks: { precision: 0 } } }))
  end

  def copilot_metrics_subjects_chart(dashboard)
    data = dashboard.subjects_data.transform_keys { |subject| t(subject, scope: 'copilot.metrics.subjects') }
    return render('shared/no_content', message: t('shared.no_content.analytics_message')) if data.empty?

    bar_chart(copilot_metrics_series(data), height: "#{[data.size * STACKED_RANKING_BAR_HEIGHT, RANKING_MIN_HEIGHT].max}px", legend: false, thousands: t('number.format.delimiter'),
                                            library: chart_bar_library(:y).deep_merge(scales: { x: { ticks: { precision: 0 } } },
                                                                                      plugins: { datalabels: RANKING_BAR_LABELS,
                                                                                                 stackedLabels: { display: true } }))
  end

  private

  def copilot_metrics_series(data)
    [{ name: t('copilot.metrics.show.messages'), data:, color: BRAND_BLUE,
       dataset: { backgroundColor: BRAND_BLUE, borderWidth: 0, borderRadius: 4, maxBarThickness: 28 } }]
  end

  def copilot_metrics_rate(rate)
    rate ? number_to_percentage(rate, precision: 1) : t('tax.blank')
  end

  def copilot_metrics_cost(dashboard)
    unit = t('integrations.accounts.edit.open_ai_price_unit')
    return t('copilot.metrics.show.cost_below_minimum', minimum: number_to_currency(0.01, unit:)) if dashboard.cost.zero? && dashboard.total_tokens.positive?

    number_to_currency(dashboard.cost.to_d, unit:)
  end

  def copilot_metrics_prices_link(dashboard)
    return if dashboard.cost || cannot?(:update, :integrations)

    link_to t('copilot.metrics.show.configure_prices'), edit_integrations_open_ai_account_path
  end
end
