module FreightSplitSummariesHelper
  TONS_PRECISION = 3

  def freight_split_summary_tons(tons)
    t('freight_split_summaries.tons', value: number_with_precision(tons, precision: TONS_PRECISION, delimiter: t('number.format.delimiter'),
                                                                         separator: t('number.format.separator')))
  end

  def freight_split_summary_month(row)
    l(row.month, format: :month_year)
  end

  def freight_split_summary_sort_menu
    sort_menu([[Atua::TransportDocument.human_attribute_name(:driver_name), :driver_name],
               [Atua::TransportDocument.human_attribute_name(:freight), :gross, :desc],
               [FreightSplit.human_attribute_name(:fleet_amount), :fleet, :desc],
               [FreightSplit.human_attribute_name(:international_amount), :international, :desc]])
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
end
