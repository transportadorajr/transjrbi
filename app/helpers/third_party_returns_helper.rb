module ThirdPartyReturnsHelper
  HIDDEN_SORT_COLUMNS = %i[documents_count gross paid icms employer_inss anticipation margin].freeze

  def third_party_return_period_label(filter_form)
    t('third_party_returns.show.period', from: l(filter_form.start_date), to: l(filter_form.end_date))
  end

  def third_party_return_period_presets
    ThirdPartyReturnFilterForm::PERIOD_PRESETS
  end

  def third_party_return_period_preset_label(preset)
    t(preset, scope: 'third_party_returns.period_presets')
  end

  def third_party_return_period_preset_path(preset)
    period = ThirdPartyReturnFilterForm.preset_period(preset)

    third_party_return_path(**request.query_parameters.symbolize_keys.except(:vehicles_page, :documents_page),
                            start_date: period.first, end_date: period.last)
  end

  def third_party_return_period_preset_link_class(preset, filter_form)
    variation = ThirdPartyReturnFilterForm.preset_period(preset) == filter_form.period ? 'btn-primary' : 'btn-outline-secondary'

    "btn btn-sm #{variation}"
  end

  def third_party_return_percentage(percentage)
    percentage ? number_to_percentage(percentage, precision: 1) : t('tax.blank')
  end

  def third_party_return_drivers(row)
    row.driver_names.any? ? row.driver_names.join(', ') : t('tax.blank')
  end

  def third_party_return_document_number(document)
    classes = 'd-block fw-semibold text-nowrap'
    return tag.span(document.number, class: classes) unless can?(:read, :transport_documents)

    link_to document.number, transport_document_path(document.id, return_to: current_return_path), class: classes
  end

  def third_party_return_paid(document)
    return tax_money(document.paid) unless document.pending?

    safe_join([tag.span(tax_money(document.paid), class: 'd-block'), third_party_return_warning_badge(:pending_badge)], ' ')
  end

  def third_party_return_notice(dashboard)
    return third_party_return_alert(t('third_party_returns.show.own_fleet_missing')) unless dashboard.ownership_known?

    pending_count = dashboard.total.pending_count
    third_party_return_alert(t('third_party_returns.show.pending_notice', count: pending_count)) if pending_count.positive?
  end

  def third_party_return_icms_notice(dashboard)
    documents = dashboard.missing_guide_documents
    return if documents.empty?

    tag.div(safe_join([t('third_party_returns.show.pending_icms_notice', amount: tax_money(dashboard.total.pending_icms)),
                       third_party_return_missing_guides(documents)], ' '),
            class: 'alert alert-info small mb-4', id: 'third_party_return_icms_notice')
  end

  def third_party_return_missing_guide_badge(document)
    third_party_return_warning_badge(:missing_guide_badge) if document.missing_guide?
  end

  def third_party_return_sortable_header(column, **)
    sortable_header(t(column, scope: 'third_party_returns.columns'), column, first_direction: column == :plate ? :asc : :desc,
                                                                             anchor: 'third_party_return_vehicles', **)
  end

  def third_party_return_sort_columns
    HIDDEN_SORT_COLUMNS.map { |column| [t(column, scope: 'third_party_returns.columns'), column, :desc] }
  end

  def third_party_return_xlsx_sheets(rows, documents)
    [third_party_return_vehicles_sheet(rows), third_party_return_documents_sheet(documents)]
  end

  private

  def third_party_return_warning_badge(key)
    status_badge(tag.span(t(key, scope: 'third_party_returns.show'), class: 'text-wrap'), kind: :warning)
  end

  def third_party_return_missing_guides(documents)
    numbers = safe_join(documents.map { |document| third_party_return_missing_guide_number(document) }, ', ')

    tag.strong(t('third_party_returns.show.missing_guides_html', count: documents.size, numbers:))
  end

  def third_party_return_missing_guide_number(document)
    return document.number unless can?(:read, :transport_documents)

    link_to document.number, transport_document_path(document.id, return_to: current_return_path), class: 'alert-link'
  end

  def third_party_return_alert(message)
    tag.div(message, class: 'alert alert-warning small mb-4', id: 'third_party_return_notice')
  end

  def third_party_return_money_fields
    [:gross, *Dashboard::ThirdPartyReturn::COSTS, :profit].map do |column|
      xlsx_field(t(column, scope: 'third_party_returns.columns'), :money, &column)
    end
  end

  def third_party_return_vehicles_sheet(rows)
    columns = [xlsx_field(t('third_party_returns.columns.plate'), &:plate),
               xlsx_field(t('third_party_returns.columns.drivers')) { |row| row.driver_names.join(', ') },
               xlsx_field(t('third_party_returns.columns.documents_count'), :integer, &:documents_count),
               *third_party_return_money_fields,
               xlsx_field(t('third_party_returns.columns.margin'), :percentage, &:margin)]

    Export::Sheet.new(name: t('third_party_returns.show.vehicles_title'), columns:, rows:)
  end

  def third_party_return_documents_sheet(documents)
    columns = [xlsx_field(t('third_party_returns.columns.issued_on'), :date) { |document| document.issued_at&.to_date },
               xlsx_field(t('third_party_returns.columns.number'), &:number),
               xlsx_field(t('third_party_returns.columns.plate'), &:plate),
               xlsx_field(t('third_party_returns.columns.driver'), &:driver_name),
               *third_party_return_money_fields]

    Export::Sheet.new(name: t('third_party_returns.show.documents_title'), columns:, rows: documents)
  end
end
