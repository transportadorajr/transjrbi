module CargoShipmentsHelper
  STATUS_KINDS = { open: :warning, forwarded: :success, canceled: :danger }.freeze
  SUPPLY_KINDS = { arriving: :info, available: :success }.freeze
  PDF_TEXT_SIZE = '8pt'.freeze
  ORIGIN_CITY_FRAME_ID = 'cargo_shipment_origin_city'.freeze
  ORIGIN_CITY_PARAMS = 'cargo_shipment[origin_city_id] cargo_shipment[suggested_origin_city_id]'.freeze

  def cargo_shipments_menu(cargo_shipment)
    menus = []

    menus << cargo_shipment_show_menu(cargo_shipment) if can?(:read, :cargo_shipments)
    menus << cargo_shipment_edit_menu(cargo_shipment) if can?(:update, :cargo_shipments)
    menus << cargo_shipment_forward_menu(cargo_shipment) if can?(:update, :cargo_shipments) && !cargo_shipment.canceled?
    menus << cargo_shipment_status_menu(cargo_shipment) if can?(:update, :cargo_shipments)

    menus
  end

  def cargo_shipment_status_label(cargo_shipment)
    t(cargo_shipment.status, scope: 'cargo_shipments.statuses')
  end

  def cargo_shipment_status_badge(cargo_shipment)
    status_badge(cargo_shipment_status_label(cargo_shipment), kind: STATUS_KINDS.fetch(cargo_shipment.status))
  end

  def cargo_shipment_priority_label(cargo_shipment)
    t(cargo_shipment.prioritized? ? :yes : :no, scope: 'cargo_shipments.priorities')
  end

  def cargo_shipment_loading_from_filter
    params.key?(:loading_from) ? params[:loading_from] : Date.current.iso8601
  end

  def cargo_shipment_row_class(cargo_shipment)
    'table-warning' if cargo_shipment.prioritized? && !cargo_shipment.canceled?
  end

  def cargo_shipment_destination(cargo_shipment)
    return cargo_shipment.destination_state if cargo_shipment.destination_city.blank?

    t('cargo_shipments.city_state', city: cargo_shipment.destination_city, state: cargo_shipment.destination_state)
  end

  def cargo_shipment_origin(cargo_shipment)
    t('cargo_shipments.city_state', city: cargo_shipment.origin_city.name, state: cargo_shipment.origin_city.state)
  end

  def cargo_shipment_sender_and_origin(cargo_shipment)
    cargo_shipment_party(cargo_shipment.sender_name, cargo_shipment_origin(cargo_shipment))
  end

  def cargo_shipment_recipient_and_destination(cargo_shipment)
    cargo_shipment_party(cargo_shipment.recipient_name, cargo_shipment_destination(cargo_shipment))
  end

  def cargo_shipment_weight_and_vehicle(cargo_shipment)
    vehicle = cargo_shipment_vehicle(cargo_shipment).presence

    safe_join([cargo_shipment_weight(cargo_shipment), (tag.small(vehicle, class: 'd-block text-body-secondary') if vehicle)].compact, ' ')
  end

  def cargo_shipment_unloading_contact_note(cargo_shipment)
    contact = cargo_shipment_unloading_contact(cargo_shipment)

    tag.small(contact, class: 'd-block') if contact.present?
  end

  def cargo_shipment_freight_visible?
    can?(:read, :cargo_shipment_freight)
  end

  def cargo_shipment_freight(cargo_shipment)
    return unless cargo_shipment_freight_visible?
    return cargo_shipment.freight_total.format if cargo_shipment.freight_total
    return if cargo_shipment.freight_rate.nil?

    t('cargo_shipments.freight_per_ton', value: cargo_shipment.freight_rate.format)
  end

  def cargo_shipment_freight_header(**)
    tag.th(CargoShipment.human_attribute_name(:freight), **) if cargo_shipment_freight_visible?
  end

  def cargo_shipment_freight_cell(cargo_shipment, **)
    tag.td(cargo_shipment_freight(cargo_shipment), **) if cargo_shipment_freight_visible?
  end

  def cargo_shipment_freight_note(cargo_shipment)
    freight = cargo_shipment_freight(cargo_shipment)
    return if freight.nil?

    tag.small(t('cargo_shipments.freight', value: freight), class: 'd-block d-xl-none text-body-secondary')
  end

  def cargo_shipment_forwarding_items(cargo_shipment)
    { **cargo_shipment_cargo_items(cargo_shipment), **cargo_shipment_freight_items(cargo_shipment) }
  end

  def cargo_shipment_weight(cargo_shipment)
    return if cargo_shipment.weight_tons.nil?

    t('cargo_shipments.weight', weight: number_with_precision(cargo_shipment.weight_tons, precision: 3, strip_insignificant_zeros: true))
  end

  def cargo_shipment_order_number(cargo_shipment)
    return if cargo_shipment.order_number.blank?

    tag.small(t('cargo_shipments.order_number', number: cargo_shipment.order_number), class: 'd-block text-body-secondary text-break')
  end

  def cargo_shipment_form_data(cargo_shipment_form)
    hidden = can?(:update, :cargo_shipment_freight) ? [] : %w[freight_rate_type freight_rate freight_total]

    { controller: 'cargo-freight order-number dependent-frame change-reason',
      order_number_customer_codes_value: cargo_shipment_form.order_number_customer_codes,
      dependent_frame_url_value: origin_city_cargo_shipments_path, dependent_frame_param_value: 'cargo_shipment[customer_code]',
      dependent_frame_selected_param_value: ORIGIN_CITY_PARAMS,
      **cargo_shipment_change_reason_values(cargo_shipment_form, except: hidden),
      action: 'input->cargo-freight#update change->cargo-freight#update change->order-number#update ' \
              'input->change-reason#update change->change-reason#update' }
  end

  def cargo_shipment_assignment_form_data(assignment_form)
    { controller: 'change-reason', action: 'input->change-reason#update change->change-reason#update',
      **cargo_shipment_change_reason_values(assignment_form) }
  end

  def cargo_shipment_forwarding(cargo_shipment)
    driver = cargo_shipment.employee && (cargo_shipment.employee.nickname.presence || cargo_shipment.employee.name)

    [driver, cargo_shipment.forwarding_note, cargo_shipment.plate, cargo_shipment.trailer_plate].compact.join(' · ')
  end

  def cargo_shipment_origin_city_label(city)
    t('cargo_shipments.city_state', city: city.name, state: city.state)
  end

  def cargo_shipment_customer_data(cargo_shipment_form)
    { order_number_target: 'customer', action: ('change->dependent-frame#reload' unless cargo_shipment_form.persisted?) }.compact
  end

  def cargo_shipment_origin_city_hint(cargo_shipment_form)
    t('cargo_shipments.form.origin_city_hint') unless cargo_shipment_form.persisted?
  end

  def cargo_shipment_driver_label(employee)
    return employee.name if employee.nickname.blank?

    t('cargo_shipments.driver_with_nickname', name: employee.name, nickname: employee.nickname)
  end

  def cargo_shipment_driver_option_label(employee)
    label = cargo_shipment_driver_label(employee)

    employee.third_party_driver? ? t('cargo_shipments.third_party_driver', driver: label) : label
  end

  def cargo_shipment_previous_third_party(cargo_shipment)
    return if cargo_shipment.forwarding_note.blank?

    alert = tag.div(t('cargo_shipment_forwardings.form.previous_third_party', name: cargo_shipment.forwarding_note),
                    class: 'alert alert-warning mb-0', id: 'cargo_shipment_previous_third_party', role: 'alert')
    tag.div(alert, class: 'col-12')
  end

  def cargo_shipment_delivery(cargo_shipment)
    [(l(cargo_shipment.delivery_on) if cargo_shipment.delivery_on), CargoShipment.delivery_time_label(cargo_shipment.delivery_time)].compact.join(' ')
  end

  def cargo_shipment_axles(cargo_shipment)
    return if cargo_shipment.axles.empty?

    t('cargo_shipments.axles', axles: cargo_shipment.axles.to_sentence(two_words_connector: t('cargo_shipments.or'),
                                                                       last_word_connector: t('cargo_shipments.or')))
  end

  def cargo_shipment_body_type(cargo_shipment)
    cargo_shipment.body_type_names.join(', ')
  end

  def cargo_shipment_vehicle(cargo_shipment)
    [cargo_shipment_axles(cargo_shipment), cargo_shipment_body_type(cargo_shipment)].compact_blank.join(' · ')
  end

  def cargo_shipment_unloading_contact(cargo_shipment)
    phone = cargo_shipment.unloading_contact_phone
    parts = [cargo_shipment.unloading_contact_name, (emergency_contact_phone_link(phone) if phone.present?)]

    safe_join(parts.compact_blank, ' · ')
  end

  def cargo_shipment_created_by(cargo_shipment)
    recorded_at = l(cargo_shipment.created_at, format: :date_time)
    return recorded_at if cargo_shipment.created_by.nil?

    t('cargo_shipments.created_by', user: cargo_shipment.created_by.name, time: recorded_at)
  end

  def cargo_shipment_cargo_items(cargo_shipment)
    {
      customer_name: cargo_shipment.customer_name, customer_document: cargo_shipment_customer_document(cargo_shipment),
      order_number: cargo_shipment.order_number, loading_on: l(cargo_shipment.loading_on), delivery: cargo_shipment_delivery(cargo_shipment),
      sender_name: cargo_shipment.sender_name, origin_city: cargo_shipment_origin(cargo_shipment),
      recipient_name: cargo_shipment.recipient_name, destination: cargo_shipment_destination(cargo_shipment),
      unloading_contact: cargo_shipment_unloading_contact(cargo_shipment), weight_tons: cargo_shipment_weight(cargo_shipment),
      axles: cargo_shipment_axles(cargo_shipment), body_type: cargo_shipment_body_type(cargo_shipment),
      prioritized: cargo_shipment_priority_label(cargo_shipment), notes: cargo_shipment.notes
    }
  end

  def cargo_shipment_reschedules(cargo_shipment, traceability)
    count = traceability.reschedules_count(cargo_shipment)
    return if count.zero?

    tag.small(t('cargo_shipments.rescheduled', count:), class: 'd-block text-warning-emphasis')
  end

  def cargo_shipment_cancellation_reason(cargo_shipment, traceability)
    version = traceability.cancellation(cargo_shipment)
    return if version&.change_reason_type.nil?

    tag.small(version.change_reason_type_name, class: 'd-block text-body-secondary text-wrap')
  end

  def cargo_shipment_cancellation_items(cargo_shipment, traceability)
    return {} unless cargo_shipment.canceled?

    { cancellation_reason: traceability.cancellation(cargo_shipment)&.change_reason }
  end

  def cargo_shipment_change_reason_section(shipment_form, form)
    render 'cargo_shipments/change_reason_section', f: form if shipment_form.stored_values.any?
  end

  def cargo_shipment_detail_items(cargo_shipment, traceability)
    {
      **cargo_shipment_cargo_items(cargo_shipment), **cargo_shipment_freight_items(cargo_shipment),
      negotiator: cargo_shipment.negotiator&.name, operator: cargo_shipment.operator&.name,
      forwarding: cargo_shipment_forwarding(cargo_shipment), status: cargo_shipment_status_badge(cargo_shipment),
      **cargo_shipment_cancellation_items(cargo_shipment, traceability),
      created_by: cargo_shipment_created_by(cargo_shipment)
    }
  end

  def cargo_shipment_freight_items(cargo_shipment)
    return {} unless cargo_shipment_freight_visible?

    type = cargo_shipment.freight_rate_type
    { freight_rate_type: type && t(type, scope: 'enums.cargo_shipment.freight_rate_type'),
      freight_rate: cargo_shipment.freight_rate&.format, freight_total: cargo_shipment.freight_total&.format }
  end

  def cargo_shipment_freight_card(cargo_shipment_form, form)
    return unless can?(:update, :cargo_shipment_freight)

    render 'cargo_shipments/freight_fields', cargo_shipment_form:, f: form
  end

  def cargo_shipment_driver_alert(cargo_shipment)
    return unless cargo_shipment.driver_unreachable?

    tag.div(t('cargo_shipments.show.driver_unreachable', driver: cargo_shipment.employee.name), class: 'alert alert-warning mt-4 mb-0',
                                                                                                id: 'cargo_shipment_driver_alert', role: 'alert')
  end

  def cargo_shipment_tabs(active)
    tabs = { fleet: fleet_positions_path, shipments: cargo_shipments_path, forwardings: cargo_shipment_forwardings_path,
             destinations: truck_destinations_path, stops: vehicle_stops_path }

    tag.ul(class: 'nav nav-pills screen-tabs mb-3', id: 'cargo_shipment_tabs') do
      safe_join(tabs.map do |tab, path|
        tag.li(class: 'nav-item') do
          link_to t(tab, scope: 'cargo_shipments.tabs'), path, class: ['nav-link', { active: tab == active }],
                                                               aria: { current: ('page' if tab == active) }
        end
      end)
    end
  end

  def cargo_shipment_forwarding_summary(cargo_shipment)
    [l(cargo_shipment.loading_on), cargo_shipment.recipient_name, cargo_shipment_destination(cargo_shipment),
     cargo_shipment_freight(cargo_shipment)].compact.join(' · ')
  end

  def cargo_shipment_forwardings_menu(cargo_shipment)
    can?(:update, :cargo_shipments) ? [cargo_shipment_forward_menu(cargo_shipment)] : []
  end

  def cargo_shipment_plate_datalist(vehicles, id:)
    tag.datalist(options_for_select(vehicles.pluck(:plate)), id:)
  end

  def cargo_shipment_customer_document(cargo_shipment)
    cargo_shipment.customer&.document
  end

  def cargo_shipment_customer_field(cargo_shipment_form, form)
    render 'components/select2', id: 'cargo_shipment_customer_select', name: "#{form.object_name}[customer_code]",
                                 options: cargo_shipment_customer_options(cargo_shipment_form), selected: cargo_shipment_form.customer_code,
                                 placeholder: t('cargo_shipments.form.customer_placeholder')
  end

  def cargo_shipment_axles_field(cargo_shipment_form, form)
    render 'components/select2', id: 'cargo_shipment_axles_select', name: "#{form.object_name}[axles][]", multiple: true,
                                 options: CargoShipment::AXLE_OPTIONS.map { |axles| [t('cargo_shipments.axles', axles:), axles.to_s] },
                                 selected: cargo_shipment_form.axles, placeholder: t('cargo_shipments.form.axles_placeholder')
  end

  def cargo_shipment_body_type_field(cargo_shipment_form, form)
    render 'components/select2', id: 'cargo_shipment_body_type_select', name: "#{form.object_name}[body_type][]", multiple: true,
                                 options: CargoShipment.body_type_options, selected: cargo_shipment_form.body_type,
                                 placeholder: t('cargo_shipments.form.body_type_placeholder')
  end

  def cargo_shipment_driver_field(assignment_form, form)
    render 'components/select2', id: 'cargo_shipment_employee_select', name: "#{form.object_name}[employee_id]",
                                 options: assignment_form.drivers.map { |employee| [cargo_shipment_driver_option_label(employee), employee.id.to_s] },
                                 selected: assignment_form.employee_id, placeholder: t('cargo_shipment_forwardings.form.driver_placeholder')
  end

  def cargo_shipment_form_url(cargo_shipment_form)
    cargo_shipment_form.persisted? ? cargo_shipment_path(cargo_shipment_form.cargo_shipment) : cargo_shipments_path
  end

  def cargo_shipment_form_submit_label(cargo_shipment_form)
    t("helpers.submit.cargo_shipment.#{cargo_shipment_form.persisted? ? :update : :create}")
  end

  def cargo_shipment_create_button
    create_button(t('cargo_shipments.index.new_cargo_shipment')) if can?(:create, :cargo_shipments)
  end

  def cargo_shipment_edit_button(cargo_shipment)
    return unless can?(:update, :cargo_shipments)

    link_to edit_cargo_shipment_path(cargo_shipment), class: 'btn btn-outline-secondary btn-round' do
      concat icon(:pencil, class: 'me-2')
      concat t('cargo_shipments.show.edit')
    end
  end

  def cargo_shipment_forward_button(cargo_shipment)
    return if cargo_shipment.canceled? || cannot?(:update, :cargo_shipments)

    link_to edit_cargo_shipment_forwarding_path(cargo_shipment), class: 'btn btn-primary btn-primary-action btn-round' do
      safe_join([icon(:truck, class: 'me-2'), t(cargo_shipment.forwarded? ? :change_forwarding : :forward, scope: 'cargo_shipments.show')])
    end
  end

  def cargo_shipment_status_button(cargo_shipment)
    return unless can?(:update, :cargo_shipments)

    if cargo_shipment.canceled?
      button_to reopen_cargo_shipment_path(cargo_shipment), method: :patch, class: 'btn btn-outline-success btn-round', form_class: 'd-inline' do
        safe_join([icon(:'arrow-counterclockwise', class: 'me-2'), t('cargo_shipments.show.reopen')])
      end
    else
      link_to cancellation_cargo_shipment_path(cargo_shipment), class: 'btn btn-outline-danger btn-round', data: { turbo_stream: true } do
        safe_join([icon(:'slash-circle', class: 'me-2'), t('cargo_shipments.show.cancel')])
      end
    end
  end

  def cargo_shipments_pdf_report(cargo_shipments)
    PdfReport.new(
      title: t('cargo_shipments.index.pdf.header'),
      columns: cargo_shipments_pdf_columns,
      text_size: PDF_TEXT_SIZE,
      rows: cargo_shipments.map do |shipment|
        [l(shipment.loading_on), cargo_shipment_delivery(shipment), shipment.customer_name,
         [shipment.sender_name, cargo_shipment_origin(shipment)].compact.join(' · '),
         [shipment.recipient_name, cargo_shipment_destination(shipment)].compact.join(' · '), cargo_shipment_weight(shipment).to_s,
         *cargo_shipment_pdf_freight(shipment), cargo_shipment_vehicle(shipment), cargo_shipment_forwarding(shipment), cargo_shipment_status_label(shipment)]
      end,
    )
  end

  def cargo_supply_menu(row)
    return [] unless row.forwardable? && can?(:update, :cargo_shipments)

    [Menu.new(name: :forward_cargo, record: row.employee, url: forwarding_cargo_shipments_path(cargo_supply_forwarding_params(row)),
              icon: :truck, data: { turbo_stream: true })]
  end

  def cargo_supply_row_id(row)
    "cargo_supply_#{row.kind}_#{row.driver_code || row.employee.id}"
  end

  def cargo_supply_kind_label(row)
    t(row.kind, scope: 'cargo_shipments.supply.kinds')
  end

  def cargo_supply_kind_badge(row)
    status_badge(cargo_supply_kind_label(row), kind: SUPPLY_KINDS.fetch(row.kind))
  end

  def cargo_supply_destination(row)
    return if row.destination_city.nil?

    t('cargo_shipments.city_state', city: row.destination_city, state: row.destination_state)
  end

  def cargo_supply_arrival(row)
    return unless row.arriving?
    return t('cargo_shipments.supply.no_estimate') if row.estimated_arrival_at.nil?

    l(row.estimated_arrival_at, format: :date_time)
  end

  def cargo_supply_logistic_status(row)
    row.position&.logistic_status if row.estimated_arrival_at
  end

  def cargo_supply_current_position(row)
    return if row.position.nil?

    remaining = t('cargo_shipments.supply.remaining_km', km: number_with_delimiter(row.position.remaining_km)) if row.position.remaining_km
    summary = safe_join([cargo_supply_position_place(row), remaining].compact, ' · ')
    safe_join([summary, cargo_supply_position_recorded_at(row.position)].compact, ' ')
  end

  def cargo_supply_position_place(row)
    city = row.position_city ? t('cargo_shipments.city_state', city: row.position_city, state: row.position.state) : row.position.address
    place = [(t('cargo_shipments.supply.at_base') if row.position.at_base?), city].compact.join(' · ')
    return if place.blank?

    content_tag(:span, place, class: 'fw-semibold', title: row.position.address)
  end

  def cargo_supply_position_recorded_at(position)
    return if position.recorded_at.nil?

    content_tag(:small, t('cargo_shipments.supply.position_recorded_at', time: l(position.recorded_at, format: :date_time)),
                class: 'd-block text-body-secondary')
  end

  def cargo_supply_trip_started_on(row)
    l(row.trip_started_on) if row.trip_started_on
  end

  def cargo_supply_shipment(row)
    cargo_supply_shipment_label(row.shipment) if row.shipment
  end

  def cargo_supply_shipment_label(shipment)
    t('cargo_shipments.supply.shipment', customer: shipment.customer_name, date: l(shipment.loading_on))
  end

  def cargo_supply_subtitle(supply)
    regions = MacroRegion.where(id: supply.region_ids).order(:name).pluck(:name)
    return t('cargo_shipments.supply.all_regions') if regions.empty?

    t('cargo_shipments.supply.regions', regions: regions.to_sentence)
  end

  def cargo_shipment_forwarding_option_label(cargo_shipment, row)
    parts = [l(cargo_shipment.loading_on), cargo_shipment.customer_name, cargo_shipment.recipient_name, cargo_shipment_destination(cargo_shipment),
             cargo_shipment_weight(cargo_shipment), cargo_shipment_freight(cargo_shipment), cargo_shipment_before_arrival(cargo_shipment, row)]

    parts.compact.join(' · ')
  end

  def cargo_shipment_forwarding_title(forwarding_form)
    row = forwarding_form.supply_row
    details = [row.driver_name, row.plate, row.truck_group&.name, cargo_supply_destination(row)].compact.join(' · ')

    t('cargo_shipments.forwarding.title', truck: details)
  end

  def cargo_shipment_forwarding_fields(forwarding_form, form)
    return render('cargo_shipments/no_compatible_shipments') if forwarding_form.cargo_shipments.none?

    render 'cargo_shipments/forwarding_fields', forwarding_form:, f: form
  end

  def cargo_shipments_xlsx_sheets(cargo_shipments, trucks)
    except = cargo_shipment_freight_visible? ? [] : CargoShipment::FREIGHT_COLUMNS

    [Export::Sheet.for(cargo_shipments, name: t('cargo_shipments.index.title'), except:), cargo_supply_xlsx_sheet(trucks)]
  end

  private

  def cargo_shipment_change_reason_values(shipment_form, except: [])
    { change_reason_stored_value: shipment_form.stored_values.except(*except),
      change_reason_required_value: shipment_form.errors.any? && shipment_form.change_reason_required? }
  end

  def cargo_shipment_customer_options(cargo_shipment_form)
    cargo_shipment_form.customer_options.map { |option| [option.label, option.code.to_s] }
  end

  def cargo_shipment_party(name, place)
    return place if name.blank?

    safe_join([name, tag.small(place, class: 'd-block text-body-secondary')], ' ')
  end

  def cargo_shipment_before_arrival(cargo_shipment, row)
    return if row.estimated_arrival_at.nil? || cargo_shipment.loading_on >= row.estimated_arrival_at.to_date

    t('cargo_shipments.forwarding.before_arrival')
  end

  def cargo_supply_forwarding_params(row)
    { employee_id: row.employee.id, macro_region_id: params[:macro_region_id].presence }.compact
  end

  def cargo_supply_xlsx_sheet(trucks)
    columns = [xlsx_field(t('cargo_shipments.supply.columns.driver'), &:driver_name),
               xlsx_field(t('cargo_shipments.supply.columns.plate'), &:plate),
               xlsx_field(CargoShipment.human_attribute_name(:truck_group)) { |row| row.truck_group&.name },
               xlsx_field(CargoShipment.human_attribute_name(:destination)) { |row| cargo_supply_destination(row) },
               xlsx_field(t('cargo_shipments.supply.columns.trip_started_on'), :date, &:trip_started_on),
               xlsx_field(t('cargo_shipments.supply.columns.estimated_arrival_at'), :datetime, &:estimated_arrival_at),
               xlsx_field(t('cargo_shipments.supply.columns.remaining_km'), :integer) { |row| row.position&.remaining_km },
               xlsx_field(t('cargo_shipments.supply.columns.kind')) { |row| cargo_supply_kind_label(row) },
               xlsx_field(t('cargo_shipments.supply.columns.shipment')) { |row| row.shipment&.customer_name }]

    Export::Sheet.new(name: t('cargo_shipments.supply.title'), columns:, rows: trucks)
  end

  def cargo_shipment_pdf_freight(cargo_shipment)
    [cargo_shipment_freight(cargo_shipment).to_s.tr(' ', TypstHelper::NO_BREAK_SPACE)] if cargo_shipment_freight_visible?
  end

  def cargo_shipments_pdf_columns
    [
      pdf_column(CargoShipment.human_attribute_name(:loading_on), '1.2fr'), pdf_column(CargoShipment.human_attribute_name(:delivery), '1.2fr'),
      pdf_column(CargoShipment.human_attribute_name(:customer_name), '2fr'),
      pdf_column(CargoShipment.human_attribute_name(:sender_name), '1.8fr'),
      pdf_column(CargoShipment.human_attribute_name(:recipient_name), '1.8fr'),
      pdf_column(CargoShipment.human_attribute_name(:weight_tons), '1fr', align: :right),
      *(pdf_column(CargoShipment.human_attribute_name(:freight), '1.4fr', align: :right) if cargo_shipment_freight_visible?),
      pdf_column(CargoShipment.human_attribute_name(:vehicle), '1.6fr'),
      pdf_column(CargoShipment.human_attribute_name(:forwarding), '2fr'),
      pdf_column(CargoShipment.human_attribute_name(:status), '1.1fr')
    ]
  end

  def cargo_shipment_show_menu(cargo_shipment)
    Menu.new(name: :show, record: cargo_shipment, url: cargo_shipment_path(cargo_shipment), icon: :eye)
  end

  def cargo_shipment_edit_menu(cargo_shipment)
    Menu.new(name: :edit, record: cargo_shipment, url: edit_cargo_shipment_path(cargo_shipment), icon: :pencil)
  end

  def cargo_shipment_forward_menu(cargo_shipment)
    Menu.new(name: :forward_cargo, record: cargo_shipment, url: edit_cargo_shipment_forwarding_path(cargo_shipment), icon: :truck)
  end

  def cargo_shipment_status_menu(cargo_shipment)
    if cargo_shipment.canceled?
      Menu.new(name: :reopen, record: cargo_shipment, url: reopen_cargo_shipment_path(cargo_shipment), icon: :'arrow-counterclockwise',
               data: { turbo_method: :patch })
    else
      Menu.new(name: :cancel, record: cargo_shipment, url: cancellation_cargo_shipment_path(cargo_shipment), icon: :'slash-circle',
               data: { turbo_stream: true })
    end
  end
end
