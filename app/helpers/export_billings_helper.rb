module ExportBillingsHelper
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
end
