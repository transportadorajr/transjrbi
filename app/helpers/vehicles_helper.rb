module VehiclesHelper
  def vehicles_menu(vehicle)
    menus = []

    menus << vehicle_show_menu(vehicle) if can?(:read, :vehicles)

    menus
  end

  def vehicle_return_path(vehicle)
    vehicle_path(vehicle, return_to: request.fullpath)
  end

  def vehicle_description(vehicle)
    tax_value([vehicle.brand, vehicle.model].compact_blank.join(' '))
  end

  def vehicle_years(vehicle)
    tax_value([vehicle.manufacture_year, vehicle.model_year].compact.join('/'))
  end

  def vehicle_odometer(vehicle)
    return tax_value(nil) if vehicle.odometer_km.nil?

    t('vehicles.odometer', distance: number_with_delimiter(vehicle.odometer_km))
  end

  def vehicle_odometer_detail(vehicle)
    return vehicle_odometer(vehicle) if vehicle.odometer_updated_at.nil?

    safe_join([vehicle_odometer(vehicle),
               tag.span(t('vehicles.odometer_updated_on', date: l(vehicle.odometer_updated_at.to_date)), class: 'text-muted text-small d-block')], ' ')
  end

  def vehicle_driver(vehicle)
    return tax_value(vehicle.driver_name) unless vehicle.driver_code && can?(:read, :drivers)

    link_to vehicle.driver_name.presence || vehicle.driver_code, driver_path(vehicle.driver_code), class: 'fw-semibold text-decoration-none'
  end

  def vehicle_empty_legs_table(empty_legs, total)
    return content_tag(:p, t('vehicles.show.no_empty_legs'), class: 'text-body-secondary mb-0') if empty_legs.none?

    render 'vehicles/empty_legs/table', empty_legs:, total:
  end

  def vehicle_maintenance_orders(maintenance_orders)
    return if maintenance_orders.nil?

    render 'vehicles/maintenance_orders/card', maintenance_orders:
  end

  def vehicle_maintenance_orders_table(maintenance_orders)
    return content_tag(:p, t('vehicles.show.no_maintenance_orders'), class: 'text-body-secondary mb-0') if maintenance_orders.none?

    render 'vehicles/maintenance_orders/table', maintenance_orders:
  end

  def vehicle_maintenance_order_number(maintenance_order)
    return maintenance_order.number unless host_module&.key.in?(%i[app maintenance]) && can?(:read, :maintenance_orders)

    link_to maintenance_order.number, maintenance_order_path(maintenance_order), class: 'fw-semibold text-decoration-none'
  end

  def vehicle_maintenance_order_finished_at(maintenance_order)
    return tax_value(nil) if maintenance_order.finished_at.nil?

    l(maintenance_order.finished_at, format: :date_time)
  end

  def vehicle_expenses(expenses, totals)
    return if expenses.nil?

    render 'vehicles/expenses/card', expenses:, totals:
  end

  def vehicle_expenses_table(expenses, totals)
    return content_tag(:p, t('vehicles.show.no_expenses'), class: 'text-body-secondary mb-0') if expenses.none?

    render 'vehicles/expenses/table', expenses:, totals:
  end

  def vehicle_expense_totals(totals)
    vehicle = totals.fetch('vehicle', Money.from_cents(0))
    freight = totals.fetch('freight', Money.from_cents(0))

    {
      t('vehicles.expenses.totals.vehicle') => vehicle,
      t('vehicles.expenses.totals.freight') => freight,
      t('vehicles.expenses.totals.total') => vehicle + freight,
    }
  end

  def vehicle_expense_origin(expense)
    return expense.allocation_name unless expense.allocation == 'freight'

    label = t('vehicles.expenses.freight_origin', number: expense.cost_object.number)
    label = link_to label, transport_document_return_path(expense.cost_object), class: 'fw-semibold text-decoration-none' if can?(:read, :transport_documents)
    return label unless expense.split?

    safe_join([label, status_badge(t('vehicles.expenses.split'), kind: :info)], ' ')
  end

  def vehicles_pdf_report(vehicles, year)
    PdfReport.new(
      title: t('vehicles.index.pdf.header'),
      subtitle: t('vehicles.index.subtitle', year:),
      columns: [pdf_column(Atua::Vehicle.human_attribute_name(:plate)), pdf_column(Atua::Vehicle.human_attribute_name(:description), '2fr'),
                pdf_column(Atua::Vehicle.human_attribute_name(:category), '1.5fr'), pdf_column(Atua::Vehicle.human_attribute_name(:years)),
                pdf_column(Atua::Vehicle.human_attribute_name(:ownership), '1.5fr'), pdf_column(Atua::Vehicle.human_attribute_name(:driver_name), '2fr'),
                pdf_column(Atua::Vehicle.human_attribute_name(:odometer_km))],
      rows: vehicles.map do |vehicle|
        [tax_value(vehicle.plate), vehicle_description(vehicle), tax_value(vehicle.category), vehicle_years(vehicle), tax_value(vehicle.ownership),
         tax_value(vehicle.driver_name), vehicle_odometer(vehicle)]
      end,
    )
  end

  private

  def vehicle_show_menu(vehicle)
    Menu.new(name: :show, record: vehicle, url: vehicle_return_path(vehicle), icon: :eye)
  end
end
