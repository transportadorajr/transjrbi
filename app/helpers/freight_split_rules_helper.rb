module FreightSplitRulesHelper
  def freight_split_rules_menu(freight_split_rule)
    menus = []

    menus << freight_split_rule_show_menu(freight_split_rule) if can?(:read, :freight_split_rules)
    menus << freight_split_rule_edit_menu(freight_split_rule) if can?(:update, :freight_split_rules)
    menus << activation_menu(freight_split_rule, active: freight_split_rule.activated?) if can?(:update, :freight_split_rules)
    menus << freight_split_rule_destroy_menu(freight_split_rule) if can?(:destroy, :freight_split_rules)

    menus
  end

  def freight_split_rule_status_badge(freight_split_rule)
    return status_badge(t('freight_split_rules.index.active'), kind: :success) if freight_split_rule.activated?

    status_badge(t('freight_split_rules.index.deactivated'), kind: :danger)
  end

  def freight_split_rule_origin(freight_split_rule)
    t('freight_split_rules.show.origin', city: freight_split_rule.origin_city, state: freight_split_rule.origin_state)
  end

  def freight_split_rule_valid_month(freight_split_rule)
    l(freight_split_rule.valid_month, format: :month_year)
  end

  def freight_split_rule_international(freight_split_rule)
    t('freight_split_rules.show.international', plate: freight_split_rule.international_plate, driver: freight_split_rule.international_driver_name)
  end

  def freight_split_rule_form_url(freight_split_rule_form)
    freight_split_rule_form.persisted? ? freight_split_rule_path(freight_split_rule_form.freight_split_rule) : freight_split_rules_path
  end

  def freight_split_rule_form_submit_label(freight_split_rule_form)
    t("helpers.submit.freight_split_rule.#{freight_split_rule_form.persisted? ? :update : :create}")
  end

  def freight_split_rule_create_button
    create_button(t('freight_split_rules.index.new_freight_split_rule')) if can?(:create, :freight_split_rules)
  end

  def freight_split_rule_edit_button(freight_split_rule)
    return unless can?(:update, :freight_split_rules)

    link_to edit_freight_split_rule_path(freight_split_rule), class: 'btn btn-outline-secondary btn-round' do
      concat icon(:pencil, class: 'me-2')
      concat t('freight_split_rules.show.edit')
    end
  end

  private

  def freight_split_rule_show_menu(freight_split_rule)
    Menu.new(name: :show, record: freight_split_rule, url: freight_split_rule_path(freight_split_rule), icon: :eye)
  end

  def freight_split_rule_edit_menu(freight_split_rule)
    Menu.new(name: :edit, record: freight_split_rule, url: edit_freight_split_rule_path(freight_split_rule), icon: :pencil)
  end

  def freight_split_rule_destroy_menu(freight_split_rule)
    Menu.new(
      name: :destroy,
      record: freight_split_rule,
      url: freight_split_rule_path(freight_split_rule),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('freight_split_rules.index.confirm_destroy'),
        turbo_method: :delete,
      },
    )
  end
end
