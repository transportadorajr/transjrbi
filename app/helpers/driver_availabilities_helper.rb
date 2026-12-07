module DriverAvailabilitiesHelper
  STATUS_KINDS = { available: :success, trip: :info, day_off: :warning, leave: :danger, vacation: :primary }.freeze
  COUNTER_KINDS = { available: :success, trip: :primary, day_off: :warning, leave: :danger, vacation: :danger }.freeze

  def driver_availability_menu(row)
    menus = []

    menus << driver_availability_manifest_menu(row.trip) if row.trip && can?(:read, :manifests)

    menus
  end

  def driver_availability_counter_cards(counts)
    cards = [counter_card(:dark, t('driver_availabilities.counters.total'), counts[:total], col_class: 'col-6 col-lg')]
    cards += Dashboard::DriverAvailability::STATUSES.map do |status|
      counter_card(COUNTER_KINDS.fetch(status), t(status, scope: 'driver_availabilities.counters'), counts[status],
                   col_class: 'col-6 col-lg')
    end

    safe_join(cards)
  end

  def driver_availability_unlinked_note(count)
    return if count.zero?

    content_tag(:p, t('driver_availabilities.index.unlinked_on_trip', count:), class: 'small text-body-secondary mb-3')
  end

  def driver_availability_status_tag(row)
    badges = [status_badge(driver_availability_status_name(row.status), kind: STATUS_KINDS.fetch(row.status))]
    badges << status_badge(t('driver_availabilities.inconsistent'), kind: :warning) if row.inconsistent?

    content_tag(:div, safe_join(badges), class: 'd-flex flex-wrap gap-1')
  end

  def driver_availability_detail(row)
    case row.status
    when :trip then driver_availability_trip_detail(row.trip)
    when :day_off then driver_availability_day_off_detail(row.entry)
    when :leave then WorkScheduleDay.human_enum_name(:leave_reason_type, row.entry.leave_reason_type)
    when :vacation then t('driver_availabilities.detail.vacation', date: l(row.vacation.end_on + 1))
    else driver_availability_last_trip(row.last_trip_at)
    end
  end

  def driver_availability_trip_duration(row)
    return tax_value(nil) unless row.status == :trip

    manifest_duration(row.trip)
  end

  def driver_availability_status_options
    options = Dashboard::DriverAvailability::STATUSES.map { |status| [driver_availability_status_name(status), status] }

    options_for_select(options, params[:status])
  end

  def driver_availability_xlsx_sheet(availability, rows)
    columns = [xlsx_field(Employee.human_attribute_name(:name)) { |row| row.employee.name },
               xlsx_field(Employee.human_attribute_name(:company_type)) { |row| row.employee.company_type_name },
               xlsx_field(t('driver_availabilities.table.status')) { |row| driver_availability_status_text(row) },
               xlsx_field(t('driver_availabilities.table.detail')) { |row| driver_availability_detail(row) },
               xlsx_field(Atua::Manifest.human_attribute_name(:plate)) { |row| row.trip&.plate },
               xlsx_field(Atua::Manifest.human_attribute_name(:trip_started_at), :datetime) { |row| row.trip&.trip_started_at }]

    Export::Sheet.new(name: t('driver_availabilities.index.sheet', date: l(availability.date)), columns:, rows:)
  end

  private

  def driver_availability_status_name(status)
    t(status, scope: 'driver_availabilities.statuses')
  end

  def driver_availability_status_text(row)
    [driver_availability_status_name(row.status), (t('driver_availabilities.inconsistent') if row.inconsistent?)].compact.join(' - ')
  end

  def driver_availability_trip_detail(manifest)
    origin = manifest.origins.first
    destination = manifest.final_destination
    route = [origin, destination].compact.map { |city, state| tax_city(city, state) }.join(' → ')

    t('driver_availabilities.detail.trip', number: manifest.number, plate: manifest.plate, route: route.presence || tax_value(nil))
  end

  def driver_availability_day_off_detail(entry)
    return t('driver_availabilities.detail.day_off') if entry.city.nil?

    t('driver_availabilities.detail.day_off_in', city: tax_city(entry.city.name, entry.city.state))
  end

  def driver_availability_last_trip(last_trip_at)
    return t('driver_availabilities.detail.no_trip') if last_trip_at.nil?

    t('driver_availabilities.detail.last_trip', date: l(last_trip_at.to_date))
  end

  def driver_availability_manifest_menu(manifest)
    Menu.new(name: :show_manifest, record: manifest, url: manifest_path(manifest), icon: :'file-earmark-text')
  end
end
