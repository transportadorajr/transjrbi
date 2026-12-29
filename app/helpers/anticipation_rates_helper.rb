module AnticipationRatesHelper
  def anticipation_rates_menu(anticipation_rate)
    menus = []

    menus << anticipation_rate_show_menu(anticipation_rate) if can?(:read, :anticipation_rates)
    menus << anticipation_rate_edit_menu(anticipation_rate) if can?(:update, :anticipation_rates)
    menus << anticipation_rate_destroy_menu(anticipation_rate) if can?(:destroy, :anticipation_rates)

    menus
  end

  def anticipation_rate_status_badge(anticipation_rate, current_ids)
    return status_badge(t('anticipation_rates.statuses.current'), kind: :success) if current_ids.include?(anticipation_rate.id)
    return status_badge(t('anticipation_rates.statuses.scheduled'), kind: :warning) if anticipation_rate.scheduled?

    status_badge(t('anticipation_rates.statuses.expired'), kind: :secondary)
  end

  def anticipation_rate_label(anticipation_rate)
    t('anticipation_rates.label', date: l(anticipation_rate.valid_from))
  end

  def anticipation_percentage(percentage)
    number_to_percentage(percentage, precision: 5, strip_insignificant_zeros: true)
  end

  def anticipation_rate_form_url(anticipation_rate_form)
    anticipation_rate_form.persisted? ? anticipation_rate_path(anticipation_rate_form.anticipation_rate) : anticipation_rates_path
  end

  def anticipation_rate_form_method(anticipation_rate_form)
    anticipation_rate_form.persisted? ? :patch : :post
  end

  def anticipation_rate_form_submit_label(anticipation_rate_form)
    t("helpers.submit.anticipation_rate.#{anticipation_rate_form.persisted? ? :update : :create}")
  end

  def anticipation_rate_create_button
    create_button(t('anticipation_rates.index.new_anticipation_rate')) if can?(:create, :anticipation_rates)
  end

  def anticipation_rate_edit_button(anticipation_rate)
    return unless can?(:update, :anticipation_rates)

    link_to edit_anticipation_rate_path(anticipation_rate), class: 'btn btn-outline-secondary btn-round' do
      concat icon(:pencil, class: 'me-2')
      concat t('anticipation_rates.show.edit')
    end
  end

  private

  def anticipation_rate_show_menu(anticipation_rate)
    Menu.new(name: :show, record: anticipation_rate, url: anticipation_rate_path(anticipation_rate), icon: :eye)
  end

  def anticipation_rate_edit_menu(anticipation_rate)
    Menu.new(name: :edit, record: anticipation_rate, url: edit_anticipation_rate_path(anticipation_rate), icon: :pencil)
  end

  def anticipation_rate_destroy_menu(anticipation_rate)
    Menu.new(
      name: :destroy,
      record: anticipation_rate,
      url: anticipation_rate_path(anticipation_rate),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('anticipation_rates.index.confirm_destroy'),
        turbo_method: :delete,
      },
    )
  end
end
