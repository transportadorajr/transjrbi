module CopilotNumbersHelper
  def copilot_numbers_menu(instance)
    menus = []

    menus << copilot_number_connection_menu(instance) if instance.activated?
    return menus unless can?(:update, :copilot_connection)

    menus << copilot_number_edit_menu(instance)
    menus << copilot_number_default_menu(instance) if instance.default_allowed?
    menus << copilot_number_activation_menu(instance) unless instance.default?

    menus
  end

  def copilot_number_create_button(account)
    create_button(t('copilot.numbers.index.new_number'), new_copilot_number_path) if account&.configured? && can?(:create, :copilot_connection)
  end

  def copilot_numbers_not_configured(account)
    render 'copilot/connections/not_configured' unless account&.configured?
  end

  def copilot_number_default_badge(instance)
    status_badge(t('copilot.numbers.index.default'), kind: :primary) if instance.default?
  end

  def copilot_number_situation_badge(instance)
    copilot_connection_badge(instance.situation)
  end

  def copilot_number_since(instance)
    return t('tax.blank') unless instance.activated? && instance.connection_changed_at

    l(instance.connection_changed_at, format: :date_time)
  end

  def copilot_number_mode_type_options
    options_for_select(Evolution::Instance.enum_options_for_select(:mode_type), params[:mode_type])
  end

  def copilot_number_status_options
    options_for_select(Evolution::Instance.statuses, params[:status])
  end

  def copilot_number_mode_type_hint(instance_form)
    t("copilot.numbers.form.#{instance_form.instance.default? ? :default_mode_type_hint : :mode_type_hint}")
  end

  def copilot_number_form_url(instance_form)
    instance_form.persisted? ? copilot_number_path(instance_form.instance) : copilot_numbers_path
  end

  def copilot_number_form_submit_label(instance_form)
    t("helpers.submit.evolution_instance.#{instance_form.persisted? ? :update : :create}")
  end

  private

  def copilot_number_connection_menu(instance)
    Menu.new(name: :connection, record: instance, url: copilot_number_connection_path(instance), icon: :'qr-code', color: :primary)
  end

  def copilot_number_edit_menu(instance)
    Menu.new(name: :edit, record: instance, url: edit_copilot_number_path(instance), icon: :pencil)
  end

  def copilot_number_default_menu(instance)
    Menu.new(name: :make_default, record: instance, url: make_default_copilot_number_path(instance), icon: :star, color: :secondary,
             data: { turbo_confirm: t('copilot.numbers.index.confirm_make_default', name: instance.name), turbo_method: :patch })
  end

  def copilot_number_activation_menu(instance)
    action = instance.activated? ? :deactivate : :activate

    Menu.new(name: action, record: instance, url: polymorphic_path(%i[copilot number], action:, id: instance),
             icon: instance.activated? ? :'slash-circle' : :'check-circle',
             data: { turbo_confirm: t("copilot.numbers.index.confirm_#{action}", name: instance.name), turbo_method: :patch })
  end
end
