module ExportShipmentsHelper
  EXPORT_STATUS_KINDS = { at_terminal: :warning, departed: :success, canceled: :danger }.freeze

  def export_shipments_menu(export_shipment)
    menus = []

    menus << export_shipment_show_menu(export_shipment) if can?(:read, :export_shipments)
    menus << export_shipment_edit_menu(export_shipment) if can?(:update, :export_shipments)
    menus << export_shipment_status_menu(export_shipment) if can?(:update, :export_shipments)

    menus
  end

  def export_shipment_title(export_shipment)
    t('export_shipments.show.heading', sender: export_shipment.sender_type_name, recipient: export_shipment.recipient_type_name)
  end

  def export_shipment_status_badge(export_shipment)
    status_badge(export_shipment.status_name, kind: EXPORT_STATUS_KINDS.fetch(export_shipment.status))
  end

  def export_shipment_weight(export_shipment)
    weight = number_with_precision(export_shipment.weight_tons, precision: 3, strip_insignificant_zeros: true)

    t('export_shipments.weight', weight:)
  end

  def export_shipment_invoice_numbers(export_shipment)
    export_shipment.national_invoice_numbers.join(', ')
  end

  def export_shipment_departure(export_shipment)
    l(export_shipment.departed_on) if export_shipment.departed_on
  end

  def export_shipment_plates(export_shipment)
    [export_shipment.plate, export_shipment.trailer_plate].compact.join(' / ')
  end

  def export_shipment_driver(export_shipment)
    cargo_shipment_driver_label(export_shipment.employee) if export_shipment.employee
  end

  def export_shipment_vehicle_and_driver(export_shipment)
    driver = export_shipment_driver(export_shipment)

    safe_join([export_shipment_plates(export_shipment).presence, (tag.small(driver, class: 'd-block text-body-secondary') if driver)].compact, ' ')
  end

  def export_shipment_recipient_and_country(export_shipment)
    safe_join([export_shipment.recipient_type_name, tag.small(export_shipment.country_name, class: 'd-block text-body-secondary')], ' ')
  end

  def export_shipment_phone_summary(export_shipment)
    lines = [export_shipment.recipient_type_name, l(export_shipment.arrived_on)]

    safe_join([*lines.map { |line| tag.small(line, class: 'd-block d-md-none text-body-secondary') },
               tag.span(export_shipment_status_badge(export_shipment), class: 'd-inline-block d-md-none mt-1')], ' ')
  end

  def export_shipments_sort_columns
    [[ExportShipment.human_attribute_name(:arrival), :arrived_on, :desc], [ExportShipment.human_attribute_name(:departure), :departed_on, :desc],
     [ExportShipment.human_attribute_name(:sender_type), :sender], [ExportShipment.human_attribute_name(:recipient_type), :recipient]]
  end

  def export_shipment_detail_items(export_shipment)
    {
      origin: t('export_shipments.origin'), sender_type: export_shipment.sender_type_name, recipient_type: export_shipment.recipient_type_name,
      country: export_shipment.country_name, product_type: export_shipment.product_type_name,
      weight_tons: export_shipment_weight(export_shipment),
      national_invoice_numbers: export_shipment_invoice_numbers(export_shipment), arrived_on: l(export_shipment.arrived_on),
      departed_on: export_shipment_departure(export_shipment), plate: export_shipment.plate, trailer_plate: export_shipment.trailer_plate,
      employee: export_shipment_driver(export_shipment), **export_shipment_cost_items(export_shipment),
      status: export_shipment_status_badge(export_shipment), created_by: cargo_shipment_created_by(export_shipment)
    }
  end

  def export_shipment_form_data
    { controller: 'export-toll', export_toll_recipients_value: ExportShipment::COUNTRIES[:argentina] }
  end

  def export_shipment_toll_class(export_shipment_form)
    ['col-12 col-lg-4', { 'd-none': !export_shipment_form.argentina? }]
  end

  def export_shipment_freight_field(form)
    render 'export_shipments/freight_field', f: form if can?(:update, :cargo_shipment_freight)
  end

  def export_shipment_plate_field(export_shipment_form, form, attribute)
    options = attribute == :plate ? export_shipment_form.plates : export_shipment_form.trailer_plates

    export_shipment_select(form, attribute, options.map { |plate| [plate, plate] }, selected: export_shipment_form.public_send(attribute))
  end

  def export_shipment_driver_field(export_shipment_form, form)
    options = export_shipment_form.drivers.map { |employee| [cargo_shipment_driver_label(employee), employee.id.to_s] }

    export_shipment_select(form, :employee_id, options, selected: export_shipment_form.employee_id)
  end

  def export_shipment_form_url(export_shipment_form)
    export_shipment_form.persisted? ? export_shipment_path(export_shipment_form.export_shipment) : export_shipments_path
  end

  def export_shipment_form_submit_label(export_shipment_form)
    t("helpers.submit.export_shipment.#{export_shipment_form.persisted? ? :update : :create}")
  end

  def export_shipment_create_button
    create_button(t('export_shipments.index.new_export_shipment')) if can?(:create, :export_shipments)
  end

  def export_shipment_edit_button(export_shipment)
    return unless can?(:update, :export_shipments)

    link_to edit_export_shipment_path(export_shipment), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:pencil, class: 'me-2'), t('export_shipments.show.edit')])
    end
  end

  def export_shipment_status_button(export_shipment)
    return unless can?(:update, :export_shipments)
    return export_shipment_reopen_button(export_shipment) if export_shipment.canceled?

    button_to cancel_export_shipment_path(export_shipment), method: :patch, class: 'btn btn-outline-danger btn-round', form_class: 'd-inline',
                                                            form: { data: { turbo_confirm: t('export_shipments.show.confirm_cancel') } } do
      safe_join([icon(:'slash-circle', class: 'me-2'), t('export_shipments.show.cancel')])
    end
  end

  def export_shipments_pdf_report(export_shipments)
    PdfReport.new(
      title: t('export_shipments.index.pdf.header'),
      columns: export_shipments_pdf_columns,
      text_size: '8pt',
      rows: export_shipments.map { |shipment| export_shipment_pdf_row(shipment) },
    )
  end

  def export_shipments_xlsx_sheet(export_shipments)
    except = cargo_shipment_freight_visible? ? [] : ExportShipment::FREIGHT_COLUMNS

    Export::Sheet.for(export_shipments, name: t('export_shipments.index.title'), except:)
  end

  private

  def export_shipment_cost_items(export_shipment)
    items = {}
    items[:argentine_toll] = export_shipment.argentine_toll&.format if export_shipment.argentina?
    items[:customs_cost] = export_shipment.customs_cost&.format
    items[:freight] = export_shipment.freight&.format if cargo_shipment_freight_visible?

    items
  end

  def export_shipment_select(form, attribute, options, selected:)
    render 'components/select2', id: "export_shipment_#{attribute}_select", name: "#{form.object_name}[#{attribute}]", options:, selected:,
                                 placeholder: t('helpers.select.prompt')
  end

  def export_shipment_reopen_button(export_shipment)
    button_to reopen_export_shipment_path(export_shipment), method: :patch, class: 'btn btn-outline-success btn-round', form_class: 'd-inline' do
      safe_join([icon(:'arrow-counterclockwise', class: 'me-2'), t('export_shipments.show.reopen')])
    end
  end

  def export_shipment_pdf_row(shipment)
    [l(shipment.arrived_on), export_shipment_departure(shipment), shipment.sender_type_name,
     [shipment.recipient_type_name, shipment.country_name].join(' · '), shipment.product_type_name, export_shipment_weight(shipment),
     export_shipment_invoice_numbers(shipment),
     export_shipment_plates(shipment), export_shipment_driver(shipment), export_shipment_pdf_money(shipment.argentine_toll),
     export_shipment_pdf_money(shipment.customs_cost), *(export_shipment_pdf_money(shipment.freight) if cargo_shipment_freight_visible?),
     shipment.status_name]
  end

  def export_shipment_pdf_money(value)
    value&.format.to_s.tr(' ', TypstHelper::NO_BREAK_SPACE)
  end

  def export_shipments_pdf_columns
    [
      export_shipment_pdf_column(:arrived_on, '1.2fr'), export_shipment_pdf_column(:departed_on, '1.2fr'),
      export_shipment_pdf_column(:sender_type, '1.1fr'), export_shipment_pdf_column(:recipient_type, '1.6fr'),
      export_shipment_pdf_column(:product_type, '1.2fr'), export_shipment_pdf_column(:weight_tons, '1fr', align: :right),
      export_shipment_pdf_column(:national_invoice_numbers, '1.3fr'),
      export_shipment_pdf_column(:vehicle, '1.2fr'), export_shipment_pdf_column(:employee, '1.6fr'),
      export_shipment_pdf_column(:argentine_toll, '1.3fr', align: :right), export_shipment_pdf_column(:customs_cost, '1.3fr', align: :right),
      *(export_shipment_pdf_column(:freight, '1.4fr', align: :right) if cargo_shipment_freight_visible?),
      export_shipment_pdf_column(:status, '1.2fr')
    ]
  end

  def export_shipment_pdf_column(attribute, width, **)
    pdf_column(ExportShipment.human_attribute_name(attribute), width, **)
  end

  def export_shipment_show_menu(export_shipment)
    Menu.new(name: :show, record: export_shipment, url: export_shipment_path(export_shipment), icon: :eye)
  end

  def export_shipment_edit_menu(export_shipment)
    Menu.new(name: :edit, record: export_shipment, url: edit_export_shipment_path(export_shipment), icon: :pencil)
  end

  def export_shipment_status_menu(export_shipment)
    if export_shipment.canceled?
      Menu.new(name: :reopen, record: export_shipment, url: reopen_export_shipment_path(export_shipment), icon: :'arrow-counterclockwise',
               data: { turbo_method: :patch })
    else
      Menu.new(name: :cancel, record: export_shipment, url: cancel_export_shipment_path(export_shipment), icon: :'slash-circle',
               data: { turbo_method: :patch, turbo_confirm: t('export_shipments.show.confirm_cancel') })
    end
  end
end
