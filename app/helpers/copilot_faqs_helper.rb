module CopilotFaqsHelper
  COPILOT_FAQ_ANSWER_LENGTH = 120

  def copilot_faqs_menu(faq)
    return [] unless can?(:update, :copilot_faqs)

    [copilot_faq_edit_menu(faq), activation_menu(faq, active: faq.activated?)]
  end

  def copilot_faq_create_button
    create_button(t('copilot.faqs.index.new_faq'), new_copilot_faq_path) if can?(:create, :copilot_faqs)
  end

  def copilot_faq_status_badge(faq)
    return status_badge(t('copilot.faqs.status.active'), kind: :success) if faq.activated?

    status_badge(t('copilot.faqs.status.inactive'), kind: :danger)
  end

  def copilot_faq_category(faq)
    faq.category.presence || t('tax.blank')
  end

  def copilot_faq_answer_excerpt(faq)
    truncate(faq.answer.squish, length: COPILOT_FAQ_ANSWER_LENGTH, separator: ' ')
  end

  def copilot_faq_category_options(categories)
    options_for_select(categories, params[:category])
  end

  def copilot_faq_status_options
    options_for_select(Copilot::Faq.statuses, params[:status])
  end

  def copilot_faq_category_suggestions(faq_form, id:)
    content_tag(:datalist, options_for_select(faq_form.categories), id:)
  end

  def copilot_faq_form_url(faq_form)
    faq_form.persisted? ? copilot_faq_path(faq_form.faq) : copilot_faqs_path
  end

  def copilot_faq_form_submit_label(faq_form)
    t("helpers.submit.copilot_faq.#{faq_form.persisted? ? :update : :create}")
  end

  private

  def copilot_faq_edit_menu(faq)
    Menu.new(name: :edit, record: faq, url: edit_copilot_faq_path(faq), icon: :pencil)
  end
end
