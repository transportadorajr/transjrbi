module ManifestsHelper
  def manifest_return_path(manifest)
    manifest_path(manifest, return_to: current_return_path)
  end

  def manifests_menu(manifest)
    menus = []

    menus << manifest_show_menu(manifest) if can?(:read, :manifests)

    menus
  end

  def manifest_sort_columns
    columns = [[Atua::Manifest.human_attribute_name(:gross_per_km), :gross_per_km, :desc]]
    columns << [Atua::Manifest.human_attribute_name(:net_per_km), :net_per_km, :desc] if can?(:read, :freight_expenses)
    columns << [Atua::Manifest.human_attribute_name(:duration), :duration, :asc]
    columns << [Atua::Manifest.human_attribute_name(:net_per_hour), :net_per_hour, :desc] if can?(:read, :freight_expenses)

    columns
  end

  def manifest_duration(manifest)
    return trip_duration_in_progress(manifest.elapsed) if manifest.in_progress?

    trip_duration(manifest.duration)
  end

  def manifest_net_per_hour_header
    return unless can?(:read, :freight_expenses)

    sortable_header(Atua::Manifest.human_attribute_name(:net_per_hour), :net_per_hour, first_direction: :desc, class: 'd-none d-lg-table-cell text-nowrap')
  end

  def manifest_net_per_hour_cell(manifest)
    return unless can?(:read, :freight_expenses)

    content_tag(:td, freight_money(manifest.net_per_hour_cents), class: 'd-none d-lg-table-cell text-nowrap')
  end

  def manifest_net_per_hour_details(manifest)
    return unless can?(:read, :freight_expenses)

    safe_join([content_tag(:dt, Atua::Manifest.human_attribute_name(:net_per_hour), class: 'col-12 col-md-3'),
               content_tag(:dd, freight_money(manifest.net_per_hour_cents), class: 'col-12 col-md-9')])
  end

  def manifest_datetime(value)
    value ? l(value, format: :date_time) : t('tax.blank')
  end

  def manifest_net_per_km_header
    return unless can?(:read, :freight_expenses)

    sortable_header(Atua::Manifest.human_attribute_name(:net_per_km), :net_per_km, first_direction: :desc, class: 'd-none d-md-table-cell text-nowrap')
  end

  def manifest_net_per_km_cell(manifest)
    return unless can?(:read, :freight_expenses)

    content_tag(:td, freight_money(manifest.net_per_km_cents), class: 'd-none d-md-table-cell text-nowrap')
  end

  def manifest_mobile_details(manifest)
    details = [[Atua::Manifest.human_attribute_name(:loaded_km), manifest_km(manifest.loaded_km)],
               [Atua::Manifest.human_attribute_name(:documents_total), freight_money(manifest.gross_cents)],
               [Atua::Manifest.human_attribute_name(:gross_per_km), freight_money(manifest.gross_per_km_cents)]]
    details << [Atua::Manifest.human_attribute_name(:net_per_km), freight_money(manifest.net_per_km_cents)] if can?(:read, :freight_expenses)

    details + [[Atua::Manifest.human_attribute_name(:customer_group), manifest_names(manifest.customer_groups)],
               [Atua::Manifest.human_attribute_name(:origin), manifest_cities(manifest.origins)],
               [Atua::Manifest.human_attribute_name(:destination), manifest_final_destination(manifest)]]
  end

  def manifest_km(distance)
    return t('tax.blank') unless distance&.positive?

    t('manifests.km', distance: number_with_precision(distance, precision: 2))
  end

  def manifest_net_per_km_details(manifest)
    return unless can?(:read, :freight_expenses)

    safe_join([content_tag(:dt, Atua::Manifest.human_attribute_name(:net_per_km), class: 'col-12 col-md-3'),
               content_tag(:dd, freight_money(manifest.net_per_km_cents), class: 'col-12 col-md-9')])
  end

  def manifest_final_destination(manifest)
    city, state = manifest.final_destination

    tax_city(city, state)
  end

  def manifest_cities(cities)
    return t('tax.blank') if cities.empty?

    safe_join(cities.map { |(city, state)| content_tag(:span, tax_city(city, state), class: 'd-block') }, ' ')
  end

  def manifest_names(names)
    return t('tax.blank') if names.empty?

    safe_join(names.map { |name| content_tag(:span, name, class: 'd-block') }, ' ')
  end

  def manifest_documents_table(manifest, documents, net_cents_by_document)
    return render('shared/no_content') if documents.none?

    render 'manifests/documents/table', manifest:, documents:, net_cents_by_document:
  end

  def manifest_document_allocated_km(document, manifest)
    document.allocated_km(manifest[:loaded_km], manifest[:gross_cents])
  end

  def manifest_document_gross_per_km(document, manifest)
    tax_money(document.per_km(document.gross_cents, manifest_document_allocated_km(document, manifest)))
  end

  def manifest_document_net_per_km_header(net_cents_by_document)
    return unless net_cents_by_document

    content_tag(:th, Atua::ManifestDocument.human_attribute_name(:net_per_km), class: 'text-nowrap')
  end

  def manifest_document_net_per_km_cell(document, manifest, net_cents_by_document)
    return unless net_cents_by_document

    net_per_km = document.per_km(document.net_cents(net_cents_by_document), manifest_document_allocated_km(document, manifest))
    content_tag(:td, tax_money(net_per_km), class: 'text-nowrap')
  end

  def manifest_document_number(document)
    transport_document = document.transport_document
    return document.transport_document_number unless transport_document&.active? && can?(:read, :transport_documents)

    link_to document.transport_document_number, transport_document_return_path(transport_document), class: 'fw-semibold text-decoration-none'
  end

  def manifest_superseded_alert(manifest)
    replacements = manifest.replacements
    return if replacements.empty?

    links = safe_join(replacements.map { |replacement| link_to(replacement.number, manifest_return_path(replacement), class: 'fw-semibold') }, ', ')

    content_tag(:div, safe_join([status_badge(t('manifests.superseded.badge'), kind: :warning), t('manifests.superseded.text'), links], ' '),
                class: 'alert alert-warning mb-4', id: 'manifest_superseded', role: 'alert')
  end

  def manifest_empty_leg_details(manifest)
    return empty_leg_disregarded_notice(manifest) if manifest.empty_leg_disregarded?
    return content_tag(:p, t('manifests.show.no_empty_leg'), class: 'text-body-secondary mb-0') unless manifest.empty_leg

    render 'manifests/empty_leg', empty_leg: manifest.empty_leg
  end

  def manifest_empty_leg_button(manifest)
    return unless manifest.trip?

    empty_leg_toggle_button(manifest, disregard: disregard_empty_leg_manifest_path(manifest, return_to: return_origin),
                                      regard: regard_empty_leg_manifest_path(manifest, return_to: return_origin))
  end

  def manifest_expenses(trip_expenses)
    return if trip_expenses.nil?

    render 'manifests/expenses/card', trip_expenses:
  end

  def manifest_expenses_table(trip_expenses)
    return content_tag(:p, t('manifests.show.no_expenses'), class: 'text-body-secondary mb-0') if trip_expenses.items.empty?

    render 'manifests/expenses/table', trip_expenses:
  end

  def manifest_expense_name(item)
    case item.kind
    when :expense then expense_link(item.record)
    when :complement_credit then manifest_complement_name(:complement_credit, item.record)
    when :complement_transfer then manifest_complement_name(:complement_transfer, item.record.complemented_transport_document)
    when :toll then t(item.record.toll_cents.to_i.positive? ? 'toll_in_freight' : 'toll_voucher', scope: 'manifests.expenses')
    else item.record.kind_type_name
    end
  end

  def manifest_duplicate_expenses_alert(trip_expenses)
    count = trip_expenses.duplicates_count
    return if count.zero?

    content_tag(:div, t('manifests.show.duplicate_alert', count:), class: 'alert alert-warning mb-3', role: :alert, id: 'duplicate_expenses')
  end

  def manifest_expense_row_class(item, trip_expenses)
    'table-warning' if trip_expenses.duplicate?(item)
  end

  def manifest_expense_duplicate_badge(item, trip_expenses)
    return unless trip_expenses.duplicate?(item)

    status_badge(t('manifests.expenses.duplicate'), kind: :warning)
  end

  def manifest_expense_kind(item)
    t(item.kind, scope: 'manifests.expenses.kinds')
  end

  def manifest_expense_detail(item)
    case item.kind
    when :expense then tax_value(item.record.payee_name)
    when :toll, :complement_credit, :complement_transfer then t('tax.blank')
    else manifest_freight_expense_detail(item.record)
    end
  end

  def manifest_expense_amount(item)
    expense_amount(item.amount, credit: item.kind == :complement_credit)
  end

  def manifests_pdf_report(manifests)
    PdfReport.new(title: t('manifests.index.pdf.header'), columns: manifests_pdf_columns, rows: manifests.map { |manifest| manifest_pdf_row(manifest) })
  end

  def manifests_pdf_columns
    columns = [pdf_column(Atua::Manifest.human_attribute_name(:mdfe)), pdf_column(Atua::Manifest.human_attribute_name(:branch_name), '1.5fr'),
               pdf_column(Atua::Manifest.human_attribute_name(:plate)), pdf_column(Atua::Manifest.human_attribute_name(:driver), '1.5fr'),
               pdf_column(Atua::Manifest.human_attribute_name(:origin), '1.5fr'), pdf_column(Atua::Manifest.human_attribute_name(:destination), '1.5fr'),
               pdf_column(Atua::Manifest.human_attribute_name(:weight_kg), align: :right),
               pdf_column(Atua::Manifest.human_attribute_name(:customer_group), '1.5fr'),
               pdf_column(Atua::Manifest.human_attribute_name(:loaded_km), align: :right),
               pdf_column(Atua::Manifest.human_attribute_name(:documents_total), align: :right),
               pdf_column(Atua::Manifest.human_attribute_name(:gross_per_km), align: :right)]
    columns << pdf_column(Atua::Manifest.human_attribute_name(:net_per_km), align: :right) if can?(:read, :freight_expenses)
    columns << pdf_column(Atua::Manifest.human_attribute_name(:duration), align: :right)
    columns << pdf_column(Atua::Manifest.human_attribute_name(:net_per_hour), align: :right) if can?(:read, :freight_expenses)

    columns
  end

  def manifest_pdf_row(manifest)
    row = [manifest.number, tax_value(manifest.branch_name), tax_value(manifest.plate), tax_value(manifest.main_driver_name),
           manifest_cities(manifest.origins), manifest_final_destination(manifest), tax_decimal(manifest.weight_kg),
           manifest_names(manifest.customer_groups), manifest_km(manifest.loaded_km), freight_money(manifest.gross_cents),
           freight_money(manifest.gross_per_km_cents)]
    row << freight_money(manifest.net_per_km_cents) if can?(:read, :freight_expenses)
    row << manifest_pdf_duration(manifest)
    row << freight_money(manifest.net_per_hour_cents) if can?(:read, :freight_expenses)

    row
  end

  private

  def manifest_pdf_duration(manifest)
    return t('trip_durations.in_progress', duration: trip_duration(manifest.elapsed)) if manifest.in_progress?

    trip_duration(manifest.duration)
  end

  def manifest_complement_name(kind, transport_document)
    t("#{kind}_html", scope: 'manifests.expenses', number: freight_expense_transport_document(transport_document))
  end

  def manifest_freight_expense_detail(freight_expense)
    parts = [freight_expense_detail(freight_expense), freight_expense_base(freight_expense), freight_expense_rate(freight_expense)]

    safe_join(parts.reject { |part| part == t('tax.blank') }, ' · ')
  end

  def manifest_show_menu(manifest)
    Menu.new(name: :show, record: manifest, url: manifest_return_path(manifest), icon: :eye)
  end
end
