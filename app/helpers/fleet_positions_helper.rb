module FleetPositionsHelper
  FLEET_SITUATION_KINDS = { on_trip: :info, at_base: :success, away: :secondary }.freeze
  FLEET_COUNTERS = {
    total: [:dark, 'truck'], without_shipment: [:danger, 'exclamation-circle'], with_shipment: [:success, 'check-circle'],
    on_trip: [:primary, 'signpost-split'], at_base: [:warning, 'house']
  }.freeze

  def fleet_position_counters(counts)
    safe_join(FLEET_COUNTERS.map do |name, (kind, icon)|
      counter_card(kind, t(name, scope: 'fleet_positions.counters'), counts.fetch(name), col_class: 'col-6 col-md-4 col-xl', icon:)
    end)
  end

  def fleet_position_row_id(row)
    "fleet_position_#{row.plate}"
  end

  def fleet_position_driver(row)
    row.driver_name || t('fleet_positions.no_driver')
  end

  def fleet_position_vehicle(row)
    [row.plate, row.truck_group&.name].compact.join(' · ')
  end

  def fleet_position_badges(row)
    badges = [status_badge(fleet_position_situation(row), kind: FLEET_SITUATION_KINDS.fetch(row.situation))]
    badges << status_badge(t('fleet_positions.maintenance'), kind: :warning) if row.maintenance

    tag.div(safe_join(badges), class: 'd-flex flex-wrap gap-1')
  end

  def fleet_position_place(row)
    return tag.span(t('fleet_positions.no_tracker'), class: 'text-body-secondary') if row.position.nil?

    safe_join([cargo_supply_current_position(row), fleet_position_signal(row.position), vehicle_stop_current(row.current_stop)].compact, ' ')
  end

  def fleet_position_destination(row)
    return if row.destination_state.nil?

    destination = [t('cargo_shipments.city_state', city: row.destination_city, state: row.destination_state), truck_destination_arrival(row)]
    safe_join([tag.span(destination.first, class: 'd-block text-break'), tag.small(destination.last, class: 'd-block text-body-secondary'),
               (status_badge(t('fleet_positions.late'), kind: :danger) if row.late)].compact, ' ')
  end

  def fleet_position_next_shipment(row)
    return status_badge(t('fleet_positions.no_shipment'), kind: :danger) unless row.with_shipment?

    link_to cargo_supply_shipment_label(row.next_shipment), cargo_shipment_path(row.next_shipment), class: 'fw-semibold text-success text-decoration-none'
  end

  def fleet_position_menu(row)
    return [] unless row.forwardable && can?(:update, :cargo_shipments)

    path = forwarding_cargo_shipments_path({ employee_id: row.employee.id, plate: row.plate,
                                             macro_region_id: (row.macro_region&.id if row.on_trip?) }.compact)
    [Menu.new(name: :forward_cargo, record: row.employee, url: path, icon: :truck, data: { turbo_stream: true })]
  end

  def fleet_positions_xlsx_sheet(rows)
    Export::Sheet.new(name: t('fleet_positions.index.title'), columns: fleet_positions_xlsx_columns, rows:)
  end

  private

  def fleet_position_situation(row)
    t(row.situation, scope: 'fleet_positions.situations')
  end

  def fleet_position_movement(position)
    t(position.moving? ? :moving : :stopped, scope: 'fleet_positions')
  end

  def fleet_position_signal(position)
    return status_badge(t('fleet_positions.outdated'), kind: :warning) if position.outdated?

    tag.small(fleet_position_movement(position), class: ['fw-semibold', position.moving? ? 'text-success' : 'text-body-secondary'])
  end

  def fleet_position_city(row)
    return if row.position.nil?

    row.position_city ? t('cargo_shipments.city_state', city: row.position_city, state: row.position.state) : row.position.address
  end

  def fleet_positions_xlsx_columns
    scope = 'fleet_positions.columns'

    [xlsx_field(t('driver', scope:), &:driver_name), xlsx_field(t('plate', scope:), &:plate),
     xlsx_field(t('truck_group', scope:)) { |row| row.truck_group&.name },
     xlsx_field(t('situation', scope:)) { |row| fleet_position_situation(row) },
     xlsx_field(t('position', scope:)) { |row| fleet_position_city(row) },
     xlsx_field(t('recorded_at', scope:), :datetime) { |row| row.position&.recorded_at },
     xlsx_field(t('movement', scope:)) { |row| fleet_position_movement(row.position) if row.position && !row.position.outdated? },
     xlsx_field(t('destination', scope:)) { |row| cargo_supply_destination(row) },
     xlsx_field(t('arrival', scope:), :date, &:expected_on),
     xlsx_field(t('region', scope:)) { |row| row.macro_region&.name },
     xlsx_field(t('maintenance', scope:)) { |row| t(row.maintenance ? :yes : :no, scope: 'cargo_shipments.priorities') },
     xlsx_field(t('next_shipment', scope:)) { |row| row.next_shipment&.customer_name },
     xlsx_field(t('next_loading_on', scope:), :date) { |row| row.next_shipment&.loading_on }]
  end
end
