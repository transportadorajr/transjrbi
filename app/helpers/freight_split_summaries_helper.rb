module FreightSplitSummariesHelper
  include ChartsHelper

  TONS_PRECISION = 3
  COMPARISON_COLORS = [ChartsHelper::BRAND_BLUE, ChartsHelper::LIGHT_BLUE].freeze
  COMPARISON_CHARTS = %i[international weight].freeze
  SPLIT_STATUS_KINDS = { applied: :success, not_applied: :danger, partial: :warning }.freeze

  def freight_split_summary_tons(tons)
    t('freight_split_summaries.tons', value: number_with_precision(tons, precision: TONS_PRECISION, delimiter: t('number.format.delimiter'),
                                                                         separator: t('number.format.separator')))
  end

  def freight_split_summary_document_number(document)
    return document.number if document.document_kind.blank?

    t('freight_split_summaries.document_number', kind: t(document.document_kind, scope: 'transport_documents.document_kinds'),
                                                 number: document.number)
  end

  def freight_split_summary_fleet(document)
    Money.from_cents(document[:export_fleet_cents])
  end

  def freight_split_summary_international(document)
    Money.from_cents(document[:export_international_cents])
  end

  def freight_split_summary_month_param(month)
    month.strftime(Dashboard::FreightSplitSummary::MONTH_FORMAT)
  end

  def freight_split_summary_documents_title(month)
    t('freight_split_summaries.show.documents_title', month: l(month, format: :month_year))
  end

  def freight_split_summary_customers_button(month)
    return unless can?(:read, :freight_split_summary)

    link_to freight_split_summary_month_path(freight_split_summary_month_param(month)), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:people, class: 'me-2'), t('freight_split_summaries.show.customers', month: l(month, format: :month_year))])
    end
  end

  def freight_split_summary_comparison_cards(comparison)
    tag.div(class: 'row g-3 mb-4', id: 'freight_split_summary_comparison') do
      safe_join(COMPARISON_CHARTS.map do |chart|
        tag.div(class: 'col-12 col-xl-6', id: "freight_split_summary_#{chart}_comparison") do
          render('freight_billings/chart_card', title: t(chart, scope: 'freight_split_summaries.comparison.titles'),
                                                subtitle: freight_split_summary_comparison_subtitle(comparison),
                                                chart: freight_split_summary_comparison_chart(comparison, chart))
        end
      end)
    end
  end

  def freight_split_summary_comparison_subtitle(comparison)
    t('freight_split_summaries.comparison.subtitle', month: l(comparison.month, format: :month_year),
                                                     previous_month: l(comparison.previous_month, format: :month_year))
  end

  def freight_split_summary_comparison_chart(comparison, chart)
    return render('shared/no_content') unless comparison.any?

    bar_chart(freight_split_summary_comparison_series(comparison.public_send(:"#{chart}_data")),
              height: "#{[comparison.customer_rows.size * RANKING_BAR_HEIGHT, RANKING_MIN_HEIGHT].max}px",
              legend: 'bottom',
              **freight_split_summary_chart_options(chart),
              library: chart_bar_library(:y).deep_merge(plugins: { datalabels: RANKING_BAR_LABELS }))
  end

  def freight_split_summary_sort_menu
    sort_menu([[Atua::TransportDocument.human_attribute_name(:driver_name), :driver_name],
               [Atua::TransportDocument.human_attribute_name(:freight), :gross, :desc],
               [Atua::TransportDocument.human_attribute_name(:export_fleet), :fleet, :desc],
               [Atua::TransportDocument.human_attribute_name(:export_international), :international, :desc]])
  end

  def freight_split_summary_explanation(rules)
    tag.div(class: 'card mb-4', id: 'freight_split_summary_explanation') do
      tag.div(class: 'card-body') do
        safe_join([tag.p(t('freight_split_summaries.show.explanation.title'), class: 'fw-semibold mb-2'),
                   tag.ul(safe_join(freight_split_summary_explanation_items(rules)), class: 'mb-0 ps-3')])
      end
    end
  end

  def freight_split_summary_explanation_items(rules)
    [*rules.map { |rule| freight_split_summary_explanation_rule(rule) },
     freight_split_summary_explanation_item(t('freight_split_summaries.show.explanation.arcelor_label'),
                                            t('freight_split_summaries.show.explanation.arcelor')),
     tag.li(t('freight_split_summaries.show.explanation.total'))]
  end

  def freight_split_summary_explanation_rule(rule)
    text = t(rule.rate_target_type, scope: 'freight_split_summaries.show.explanation.rules',
                                    rate: tax_money(rule.rate), plate: rule.international_plate, driver: rule.international_driver_name)

    freight_split_summary_explanation_item(t('freight_split_summaries.show.explanation.rule_label', name: rule.name), text)
  end

  def freight_split_summary_explanation_item(label, text)
    tag.li(safe_join([tag.span(label, class: 'fw-semibold'), text], ' '))
  end

  def freight_split_summary_customer_shares(rows)
    return if rows.empty?

    tag.div(id: 'freight_split_summary_customers') do
      safe_join(rows.map { |row| freight_split_summary_customer_share(row) })
    end
  end

  def freight_split_summary_customer_share(row)
    tag.section(class: 'mb-4') do
      safe_join([tag.h2(row.customer, class: 'h5 fw-semibold mb-3 text-break'),
                 tag.div(freight_split_summary_customer_cards(row), class: 'row g-3')])
    end
  end

  def freight_split_summary_customer_cards(row)
    safe_join([
      counter_card(:teal, freight_split_summary_share_label(:fleet, row.fleet_percentage), tax_money(row.fleet), icon: :truck),
      counter_card(:orange, freight_split_summary_share_label(:international, row.international_percentage), tax_money(row.international),
                   icon: :'globe-americas'),
      counter_card(:primary, t('freight_split_summaries.customer_shares.freight'), tax_money(row.freight)),
    ])
  end

  def freight_split_summary_share_label(share, percentage)
    label = t(share, scope: 'freight_split_summaries.customer_shares')
    return label if percentage.nil?

    t('freight_split_summaries.customer_shares.label', label:, percentage: number_to_percentage(percentage, precision: 0))
  end

  def freight_split_summary_counter_cards(totals)
    col_class = 'col-12 col-md-6 col-xl-3'

    safe_join([
      counter_card(:dark, t('freight_split_summaries.show.documents_count'), totals.documents_count, col_class:),
      counter_card(:dark, t('freight_split_summaries.show.weight'), freight_split_summary_tons(totals.weight_tons), col_class:),
      counter_card(:primary, t('freight_split_summaries.show.fleet'), tax_money(totals.fleet), col_class:),
      counter_card(:primary, t('freight_split_summaries.show.international'), tax_money(totals.international), col_class:),
    ])
  end

  def freight_split_summary_comparison_series(series)
    series.zip(COMPARISON_COLORS).map do |serie, color|
      serie.merge(color:, dataset: { backgroundColor: color, borderWidth: 0, borderRadius: 4, maxBarThickness: 28 })
    end
  end

  def freight_split_summary_chart_options(chart)
    return chart_money_options if chart == :international

    { suffix: t('freight_split_summaries.comparison.tons_suffix'), thousands: t('number.format.delimiter'),
      decimal: t('number.format.separator'), round: TONS_PRECISION }
  end

  def freight_split_summary_month_title(month)
    t('freight_split_summary_months.show.title', month: l(month, format: :month_year))
  end

  def freight_split_summary_back_path(month)
    freight_split_summary_path(month: freight_split_summary_month_param(month))
  end

  def freight_split_month_counter_cards(totals)
    col_class = 'col-12 col-md-6 col-xl-3'

    safe_join([
      counter_card(:dark, t('freight_split_summary_months.show.split_count'), totals.split_count, col_class:),
      counter_card(:warning, t('freight_split_summary_months.show.unsplit_count'), totals.unsplit_count, col_class:),
      counter_card(:primary, t('freight_split_summary_months.show.international'), tax_money(totals.international), col_class:),
      counter_card(:primary, t('freight_split_summary_months.show.unsplit_freight'), tax_money(totals.unsplit_freight), col_class:),
    ])
  end

  def freight_split_month_customer(row)
    tax_value(row.customer)
  end

  def freight_split_month_status_badge(row)
    status_badge(t(row.split_status, scope: 'freight_split_summary_months.split_statuses'), kind: SPLIT_STATUS_KINDS.fetch(row.split_status))
  end

  def freight_split_month_origin(document)
    t('freight_split_summary_months.documents.origin_value', city: tax_value(document.origin_city), state: tax_value(document.origin_state))
  end

  def freight_split_month_reason(dashboard, document)
    t(dashboard.unsplit_reason(document), scope: 'freight_split_summary_months.reasons')
  end

  def freight_split_month_documents_sort_menu
    sort_menu([[Atua::TransportDocument.human_attribute_name(:issued_at), :issued_at, :desc],
               [Atua::TransportDocument.human_attribute_name(:taker_name), :taker_name],
               [Atua::TransportDocument.human_attribute_name(:freight), :gross, :desc]])
  end
end
