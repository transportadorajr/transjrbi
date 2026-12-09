module FreightSplitSummariesHelper
  TONS_PRECISION = 3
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

  def freight_split_summary_month(row)
    l(row.month, format: :month_year)
  end

  def freight_split_summary_sort_menu
    sort_menu([[Atua::TransportDocument.human_attribute_name(:driver_name), :driver_name],
               [Atua::TransportDocument.human_attribute_name(:freight), :gross, :desc],
               [Atua::TransportDocument.human_attribute_name(:export_fleet), :fleet, :desc],
               [Atua::TransportDocument.human_attribute_name(:export_international), :international, :desc]])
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

  def freight_split_summary_month_menu(row)
    menus = []

    menus << freight_split_summary_month_show_menu(row) if can?(:read, :freight_split_summary)

    menus
  end

  def freight_split_summary_month_title(month)
    t('freight_split_summary_months.show.title', month: l(month, format: :month_year))
  end

  def freight_split_summary_back_path
    freight_split_summary_path(freight_split_summary_filter_params)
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

  private

  def freight_split_summary_month_show_menu(row)
    Menu.new(name: :show, record: row, url: freight_split_summary_month_path(row.month.strftime('%Y-%m'), freight_split_summary_filter_params),
             icon: :eye)
  end

  def freight_split_summary_filter_params
    request.query_parameters.slice('start_date', 'end_date').compact_blank.symbolize_keys
  end
end
