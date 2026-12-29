module VehicleStopsHelper
  VEHICLE_STOP_KINDS = { 'loading' => :info, 'unloading' => :primary }.freeze
  VEHICLE_STOP_PRECISION_KINDS = { 'address' => :success, 'city' => :warning }.freeze

  def vehicle_stop_counters(count, averages)
    safe_join([
      counter_card(:dark, t('vehicle_stops.counters.total'), count, icon: 'geo-alt'),
      counter_card(:cyan, t('vehicle_stops.counters.loading'), vehicle_stop_duration(averages.fetch(:loading)), icon: 'box-arrow-in-down'),
      counter_card(:primary, t('vehicle_stops.counters.unloading'), vehicle_stop_duration(averages.fetch(:unloading)), icon: 'box-arrow-up'),
    ])
  end

  def vehicle_stop_duration(seconds)
    return t('tax.blank') if seconds.nil?

    hours, minutes = (seconds / 60).divmod(60)
    t('vehicle_stops.duration', hours:, minutes: minutes.to_s.rjust(2, '0'))
  end

  def vehicle_stop_kind_badge(stop)
    status_badge(stop.kind_type_name, kind: VEHICLE_STOP_KINDS.fetch(stop.kind_type))
  end

  def vehicle_stop_place(stop)
    t('cargo_shipments.city_state', city: stop.city, state: stop.state) if stop.city.present? && stop.state.present?
  end

  def vehicle_stop_left_at(stop)
    stop.ongoing? ? status_badge(t('vehicle_stops.ongoing'), kind: :warning) : l(stop.left_at, format: :date_time)
  end

  def vehicle_stop_origin(stop)
    return status_badge(stop.precision_type_name, kind: VEHICLE_STOP_PRECISION_KINDS.fetch(stop.precision_type)) unless stop.adjusted?

    author = tag.small(stop.adjusted_by.name, class: 'd-block text-body-secondary') if stop.adjusted_by
    safe_join([status_badge(t('vehicle_stops.adjusted'), kind: :secondary), author].compact, ' ')
  end

  def vehicle_stop_current(stop)
    return if stop.nil?

    tag.small(t(stop.kind_type, scope: 'vehicle_stops.current', duration: vehicle_stop_duration(stop.duration)), class: 'd-block fw-semibold text-primary')
  end

  def vehicle_stop_create_button
    create_button(t('vehicle_stops.index.new_vehicle_stop')) if can?(:update, :cargo_shipments)
  end

  def vehicle_stops_menu(stop)
    return [] if stop.ongoing? || cannot?(:update, :cargo_shipments)

    [Menu.new(name: :edit, record: stop, url: edit_vehicle_stop_path(stop), icon: :pencil)]
  end

  def vehicle_stop_arrived_from_filter
    params.fetch(:arrived_from) { VehicleStopsController::LISTED_PERIOD.ago.to_date.iso8601 }
  end

  def vehicle_stop_form_url(vehicle_stop_form)
    vehicle_stop_form.persisted? ? vehicle_stop_path(vehicle_stop_form.vehicle_stop) : vehicle_stops_path
  end

  def vehicle_stop_form_submit_label(vehicle_stop_form)
    t("helpers.submit.vehicle_stop.#{vehicle_stop_form.persisted? ? :update : :create}")
  end
end
