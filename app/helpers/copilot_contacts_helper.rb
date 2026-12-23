module CopilotContactsHelper
  def copilot_contacts_menu(contact)
    return [] unless can?(:update, :copilot_contacts)

    [copilot_contact_edit_menu(contact), activation_menu(contact, active: contact.activated?)]
  end

  def copilot_contact_create_button
    create_button(t('copilot.contacts.index.new_contact'), new_copilot_contact_path) if can?(:create, :copilot_contacts)
  end

  def copilot_contact_status_badge(contact)
    return status_badge(t('copilot.contacts.status.active'), kind: :success) if contact.activated?

    status_badge(t('copilot.contacts.status.inactive'), kind: :danger)
  end

  def copilot_contact_employee_name(contact)
    contact.employee&.name || t('tax.blank')
  end

  def copilot_contact_driver_name(contact, driver_names)
    driver = contact.effective_driver
    return t('tax.blank') if driver.nil?

    driver_names[driver.code].presence || copilot_contact_driver_label(driver)
  end

  def copilot_contact_default_plate(contact)
    contact.default_plate || t('tax.blank')
  end

  def copilot_contact_profile_type_options
    options_for_select(Copilot::Contact.enum_options_for_select(:profile_type), params[:profile_type])
  end

  def copilot_contact_status_options
    options_for_select(Copilot::Contact.statuses, params[:status])
  end

  def copilot_contact_employee_options(contact_form)
    contact_form.available_employees.map { |employee| [employee.name, employee.id] }
  end

  def copilot_contact_driver_options(contact_form)
    options = contact_form.available_drivers.map do |driver|
      [t('copilot.contacts.driver', name: driver.driver_name, code: driver.driver_code), driver.driver_code]
    end
    current = contact_form.current_driver
    return options if current.nil? || options.any? { |_, code| code == current.code }

    [[copilot_contact_driver_label(current), current.code], *options]
  end

  def copilot_contact_form_url(contact_form)
    contact_form.persisted? ? copilot_contact_path(contact_form.contact) : copilot_contacts_path
  end

  def copilot_contact_form_submit_label(contact_form)
    t("helpers.submit.copilot_contact.#{contact_form.persisted? ? :update : :create}")
  end

  private

  def copilot_contact_driver_label(driver)
    return t('copilot.contacts.driver_code', code: driver.code) if driver.display_name.blank?

    t('copilot.contacts.driver', name: driver.display_name, code: driver.code)
  end

  def copilot_contact_edit_menu(contact)
    Menu.new(name: :edit, record: contact, url: edit_copilot_contact_path(contact), icon: :pencil)
  end
end
