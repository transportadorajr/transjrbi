module TruckDestinationsHelper
  def truck_destination_region_name(region)
    truck_destination_region_label(region.macro_region, region.key, region.state)
  end

  def truck_destination_region_options(destinations)
    destinations.regions.map { |region| [truck_destination_region_name(region), region.key] }.sort
  end

  def truck_destination_region_class(region, filter_form)
    ['card h-100 position-relative', { 'border-primary': region.key == filter_form.region }]
  end

  def truck_destination_region_path(region)
    truck_destinations_path(**truck_destination_period_params, region: region.key, anchor: 'truck_destinations')
  end

  def truck_destination_all_regions_link(filter_form)
    return if filter_form.region.blank?

    link_to t('truck_destinations.index.all_regions'), truck_destinations_path(**truck_destination_period_params),
            class: 'btn btn-sm btn-outline-secondary btn-round'
  end

  def truck_destination_groups(region)
    safe_join(region.truck_groups.map do |truck_group, count|
      tag.span("#{truck_destination_group_name(truck_group)}: #{count}", class: 'badge bg-primary-subtle text-primary-emphasis')
    end)
  end

  def truck_destination_days(region)
    safe_join(region.days.map do |date, count|
      tag.span("#{l(date, format: :week_day)}: #{count}", class: 'badge bg-body-secondary text-body')
    end)
  end

  def truck_destination_without_return(region)
    return if region.rows.empty?

    count = region.without_return_count
    tag.span(t('truck_destinations.index.without_return', count:), class: count.zero? ? 'text-success' : 'text-danger')
  end

  def truck_destination_undated(region)
    return if region.undated_count.zero?

    tag.span(t('truck_destinations.index.undated', count: region.undated_count), class: 'text-body-secondary')
  end

  def truck_destination_open_shipments(region, filter_form)
    return if region.macro_region.nil?
    return tag.span(t('truck_destinations.index.no_open_shipments'), class: 'text-body-secondary') if region.open_shipments_count.zero?

    link_to t('truck_destinations.index.open_shipments', count: region.open_shipments_count),
            cargo_shipment_forwardings_path(macro_region_id: region.macro_region.id, loading_from: filter_form.start_date.iso8601),
            class: 'position-relative z-2 fw-semibold'
  end

  def truck_destination_group_name(truck_group)
    truck_group&.name || t('truck_destinations.unknown_group')
  end

  def truck_destination_city(row)
    row.city ? t('cargo_shipments.city_state', city: row.city, state: row.state) : row.state
  end

  def truck_destination_arrival(row)
    return t('truck_destinations.no_estimate') unless row.dated?

    row.arrival_at ? l(row.arrival_at, format: :date_time) : l(row.expected_on)
  end

  def truck_destination_late_badge(row)
    status_badge(t('truck_destinations.late'), kind: :danger) if row.late?
  end

  def truck_destination_situation(row)
    row.trip ? t('truck_destinations.on_trip', date: l(row.started_on)) : t('truck_destinations.to_load', date: l(row.started_on))
  end

  def truck_destination_return(row)
    return tag.span(t('truck_destinations.no_return'), class: 'text-danger') if row.return_shipment.nil?

    link_to truck_destination_return_label(row), cargo_shipment_path(row.return_shipment), class: 'text-decoration-none'
  end

  def truck_destinations_xlsx_sheet(rows)
    Export::Sheet.new(name: t('truck_destinations.index.title'), columns: truck_destinations_xlsx_columns, rows:)
  end

  private

  def truck_destination_period_params
    params.permit(:start_date, :end_date, :truck_group_id).to_h.symbolize_keys.compact_blank
  end

  def truck_destination_return_label(row)
    shipment = row.return_shipment
    shipment && t('cargo_shipments.supply.shipment', customer: shipment.customer_name, date: l(shipment.loading_on))
  end

  def truck_destinations_xlsx_columns
    scope = 'truck_destinations.columns'

    [xlsx_field(t('driver', scope:), &:driver_name), xlsx_field(t('plate', scope:), &:plate),
     xlsx_field(t('truck_group', scope:)) { |row| truck_destination_group_name(row.truck_group) },
     xlsx_field(t('region', scope:)) { |row| truck_destination_region_label(row.macro_region, row.region_key, row.state) },
     xlsx_field(t('city', scope:)) { |row| truck_destination_city(row) },
     xlsx_field(t('arrival', scope:), :date, &:expected_on),
     xlsx_field(t('late', scope:)) { |row| t(row.late? ? 'yes' : 'no', scope: 'cargo_shipments.priorities') },
     xlsx_field(t('situation', scope:)) { |row| truck_destination_situation(row) },
     xlsx_field(t('return_shipment', scope:)) { |row| truck_destination_return_label(row) }]
  end

  def truck_destination_region_label(macro_region, key, state)
    macro_region&.name || t(key.delete_prefix("#{state}-"), scope: 'truck_destinations.regions', state:)
  end
end
