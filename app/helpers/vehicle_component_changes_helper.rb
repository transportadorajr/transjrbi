module VehicleComponentChangesHelper
  def vehicle_component_changes_menu(change)
    menus = []

    menus << vehicle_component_change_edit_menu(change) if can?(:update, :vehicle_component_changes)

    menus
  end

  def vehicle_component_change_create_button
    create_button(t('vehicle_component_changes.index.new_change')) if can?(:create, :vehicle_component_changes)
  end

  def vehicle_component_change_alerts_button
    return unless can?(:read, :component_change_alerts)

    link_to component_change_alert_path(VehicleComponentChange::COMPONENTS.first), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:'exclamation-triangle', class: 'me-2'), t('vehicle_component_changes.index.alerts')])
    end
  end

  def vehicle_component_change_form_url(change_form)
    change_form.persisted? ? vehicle_component_change_path(change_form.vehicle_component_change) : vehicle_component_changes_path
  end

  def vehicle_component_change_submit_label(change_form)
    t("helpers.submit.vehicle_component_change.#{change_form.persisted? ? :update : :create}")
  end

  def vehicle_component_change_plate_options(plates)
    plates.map { |plate| [plate, plate] }
  end

  def vehicle_component_change_component_options
    VehicleComponentChange.enum_options_for_select(:component_type)
  end

  def vehicle_component_change_interval_hint
    t('vehicle_component_changes.form.interval_hint', interval: number_with_delimiter(VehicleComponentChange.default_interval_km(:oil)))
  end

  def vehicle_component_change_source_options
    VehicleComponentChange.sources
  end

  def vehicle_component_change_cost(change)
    cost = tax_money(change.cost)
    return cost unless change.atua_expense && can?(:read, :expenses)

    link_to cost, expense_path(change.atua_expense)
  end

  def vehicle_component_change_review_badge(change)
    return unless change.odometer_review?

    content_tag(:span, status_badge(t('vehicle_component_changes.row.odometer_review'), kind: :warning),
                title: t('vehicle_component_changes.row.odometer_review_hint'), class: 'd-inline-block ms-1')
  end

  def component_change_km(distance)
    return tax_value(nil) if distance.nil?

    t('vehicle_component_changes.km', distance: number_with_delimiter(distance))
  end

  private

  def vehicle_component_change_edit_menu(change)
    Menu.new(name: :edit, record: change, url: edit_vehicle_component_change_path(change), icon: :pencil)
  end
end
