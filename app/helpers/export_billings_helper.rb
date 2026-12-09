module ExportBillingsHelper
  SPLIT_STATUS_KINDS = { applied: :success, not_applied: :secondary, partial: :warning }.freeze

  def export_billing_month(row)
    l(row.month, format: :month_year)
  end

  def export_billing_sort_menu
    sort_menu([[Atua::TransportDocument.human_attribute_name(:issued_at), :issued_at, :desc],
               [Atua::TransportDocument.human_attribute_name(:taker_name), :taker_name],
               [Atua::TransportDocument.human_attribute_name(:freight), :gross, :desc],
               [t('export_billings.documents.amount'), :export_billing, :desc]])
  end

  def export_billing_counter_cards(totals)
    col_class = 'col-12 col-md-6 col-xl-3'

    safe_join([
      counter_card(:primary, t('export_billings.show.total'), tax_money(totals.total), col_class:),
      counter_card(:purple, t('export_billings.show.billing'), tax_money(totals.billing), col_class:, icon: 'receipt'),
      counter_card(:orange, t('export_billings.show.split'), tax_money(totals.split), col_class:, icon: 'diagram-3'),
      counter_card(:dark, t('export_billings.show.documents_count'), totals.documents_count, col_class:),
    ])
  end

  def export_billing_month_menu(row)
    menus = []

    menus << export_billing_month_show_menu(row) if can?(:read, :export_billing)

    menus
  end

  def export_billing_month_title(month)
    t('export_billing_months.show.title', month: l(month, format: :month_year))
  end

  def export_billing_back_path
    export_billing_path(export_billing_filter_params)
  end

  def export_billing_customer(row)
    tax_value(row.customer)
  end

  def export_billing_split_badge(row)
    status_badge(t(row.split_status, scope: 'export_billing_months.split_statuses'), kind: SPLIT_STATUS_KINDS.fetch(row.split_status))
  end

  private

  def export_billing_month_show_menu(row)
    Menu.new(name: :show, record: row, url: export_billing_month_path(row.month.strftime('%Y-%m'), export_billing_filter_params), icon: :eye)
  end

  def export_billing_filter_params
    request.query_parameters.slice('start_date', 'end_date').compact_blank.symbolize_keys
  end
end
