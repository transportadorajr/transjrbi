module ComponentChangeAlertsHelper
  def component_change_alert_counters(counts)
    safe_join(Dashboard::ComponentChangeAlerts::BANDS.map do |band|
      counter_card(Dashboard::ComponentChangeAlerts::BAND_KINDS.fetch(band), t(band, scope: 'component_change_alerts.bands'), counts.fetch(band),
                   col_class: 'col-12 col-md-6 col-xl-3')
    end)
  end

  def component_change_alert_badge(row)
    label = row.overdue? ? t('component_change_alerts.show.overdue') : t(row.band, scope: 'component_change_alerts.bands')

    status_badge(label, kind: Dashboard::ComponentChangeAlerts::BAND_KINDS.fetch(row.band))
  end

  def component_change_alert_title(component_type)
    t(component_type, scope: 'component_change_alerts.show.titles')
  end

  def component_change_alert_subtitle(component_type)
    t(component_type, scope: 'component_change_alerts.show.subtitles')
  end

  def component_change_alert_last_change(row)
    return tax_value(nil) if row.change.nil?

    safe_join([component_change_km(row.change.odometer_km), tag.span(l(row.change.changed_on), class: 'text-muted text-small d-block')], ' ')
  end

  def component_change_alert_current_km(row)
    return tax_value(nil) if row.odometer.nil?

    safe_join([component_change_km(row.current_km),
               tag.span(t(row.odometer.source, scope: 'component_change_alerts.table.sources', date: l(row.odometer.read_on)),
                        class: 'text-muted text-small d-block')], ' ')
  end

  def component_change_alert_next_change(row)
    component_change_km(row.change&.next_change_km)
  end

  def component_change_alert_menu(row)
    menus = []

    menus << component_change_alert_register_menu(row) if can?(:create, :vehicle_component_changes)

    menus
  end

  def component_change_alert_band_options
    options_for_select(Dashboard::ComponentChangeAlerts.bands, params[:band])
  end

  def component_change_alert_component_options
    options_for_select(VehicleComponentChange.enum_options_for_select(:component_type), params[:component_type])
  end

  def component_change_alerts_xlsx_sheet(rows, component_type)
    Export::Sheet.new(name: component_change_alert_title(component_type), columns: component_change_alert_columns, rows:)
  end

  private

  def component_change_alert_register_menu(row)
    Menu.new(name: :register_change, record: row.vehicle, url: new_vehicle_component_change_path(plate: row.plate, component_type: row.component_type), icon: :'plus-circle')
  end

  def component_change_alert_columns
    [component_change_alert_field(:plate, &:plate),
     component_change_alert_field(:changed_on, :date) { |row| row.change&.changed_on },
     component_change_alert_field(:odometer_km, :integer) { |row| row.change&.odometer_km },
     component_change_alert_field(:current_km, :integer, &:current_km),
     component_change_alert_field(:next_change_km, :integer) { |row| row.change&.next_change_km },
     component_change_alert_field(:remaining_km, :integer, &:remaining_km),
     component_change_alert_field(:band) { |row| t(row.band, scope: 'component_change_alerts.bands') }]
  end

  def component_change_alert_field(column, type = :string, &)
    xlsx_field(t(column, scope: 'component_change_alerts.xlsx'), type, &)
  end
end
