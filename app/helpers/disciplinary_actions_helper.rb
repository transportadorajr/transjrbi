module DisciplinaryActionsHelper
  DISCIPLINARY_ACTION_KINDS = { verbal_warning: :info, written_warning: :warning, suspension: :danger }.freeze
  DISCIPLINARY_ACTION_COUNTER_KINDS = { verbal_warning: :warning, written_warning: :warning, suspension: :danger }.freeze

  def disciplinary_actions_menu(disciplinary_action)
    menus = []

    menus << disciplinary_action_edit_menu(disciplinary_action) if can?(:update, :disciplinary_actions)
    menus << disciplinary_action_destroy_menu(disciplinary_action) if can?(:destroy, :disciplinary_actions)

    menus
  end

  def disciplinary_action_counter_cards(counts)
    safe_join(
      [
        counter_card(:dark, t('disciplinary_actions.index.total'), counts.values.sum, col_class: 'col-6 col-lg-3'),
        *DisciplinaryAction::KINDS.map do |kind|
          counter_card(DISCIPLINARY_ACTION_COUNTER_KINDS.fetch(kind), DisciplinaryAction.human_enum_name(:kind_type, kind), counts.fetch(kind),
                       col_class: 'col-6 col-lg-3')
        end,
      ],
    )
  end

  def disciplinary_action_kind_badge(disciplinary_action)
    status_badge(disciplinary_action.kind_type_name, kind: DISCIPLINARY_ACTION_KINDS.fetch(disciplinary_action.kind_type.to_sym))
  end

  def disciplinary_action_suspension_text(disciplinary_action)
    return t('tax.blank') unless disciplinary_action.suspension? && disciplinary_action.suspension_days

    t('disciplinary_actions.suspension_period', count: disciplinary_action.suspension_days,
                                                start: disciplinary_action_date(disciplinary_action.suspension_start_on),
                                                finish: disciplinary_action_date(disciplinary_action.suspension_end_on))
  end

  def disciplinary_action_date(date)
    date ? l(date) : t('tax.blank')
  end

  def disciplinary_action_employee_field(form, disciplinary_action_form)
    if disciplinary_action_form.persisted?
      form.input_field :employee_id, as: :select, collection: disciplinary_action_employee_options(disciplinary_action_form), disabled: true,
                                     class: 'form-select bg-light'
    else
      render 'components/select2', id: 'disciplinary_action_employee_select', name: "#{form.object_name}[employee_id]",
                                   options: disciplinary_action_employee_options(disciplinary_action_form),
                                   selected: disciplinary_action_form.employee_id,
                                   placeholder: t('disciplinary_actions.form.employee_placeholder')
    end
  end

  def disciplinary_action_employee_options(disciplinary_action_form)
    disciplinary_action_form.available_employees.map { |employee| [employee.name, employee.id] }
  end

  def disciplinary_action_suspension_fields_class(disciplinary_action_form)
    disciplinary_action_form.suspension? ? 'row g-3' : 'row g-3 d-none'
  end

  def disciplinary_action_kind_type_options
    options_for_select(DisciplinaryAction.enum_options_for_select(:kind_type), params[:kind_type])
  end

  def disciplinary_action_company_type_options
    options_for_select(Employee.enum_options_for_select(:company_type), params[:company_type])
  end

  def disciplinary_action_form_url(disciplinary_action_form)
    disciplinary_action_form.persisted? ? disciplinary_action_path(disciplinary_action_form.disciplinary_action) : disciplinary_actions_path
  end

  def disciplinary_action_form_submit_label(disciplinary_action_form)
    t("helpers.submit.disciplinary_action.#{disciplinary_action_form.persisted? ? :update : :create}")
  end

  def disciplinary_action_create_button
    create_button(t('disciplinary_actions.index.new_disciplinary_action')) if can?(:create, :disciplinary_actions)
  end

  def disciplinary_action_pdf_report(disciplinary_actions)
    PdfReport.new(
      title: t('disciplinary_actions.index.pdf.header'),
      columns: [pdf_column(DisciplinaryAction.human_attribute_name(:employee), '2fr'), pdf_column(DisciplinaryAction.human_attribute_name(:kind_type)),
                pdf_column(DisciplinaryAction.human_attribute_name(:occurred_on)),
                pdf_column(t('disciplinary_actions.suspension'), '1.5fr'),
                pdf_column(DisciplinaryAction.human_attribute_name(:reason), '3fr')],
      rows: disciplinary_actions.map do |disciplinary_action|
        [disciplinary_action.employee.name, disciplinary_action.kind_type_name, l(disciplinary_action.occurred_on),
         disciplinary_action_suspension_text(disciplinary_action), disciplinary_action.reason]
      end,
    )
  end

  private

  def disciplinary_action_edit_menu(disciplinary_action)
    Menu.new(name: :edit, record: disciplinary_action, url: edit_disciplinary_action_path(disciplinary_action), icon: :pencil)
  end

  def disciplinary_action_destroy_menu(disciplinary_action)
    Menu.new(
      name: :destroy,
      record: disciplinary_action,
      url: disciplinary_action_path(disciplinary_action),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('disciplinary_actions.index.confirm_destroy'),
        turbo_method: :delete,
      },
    )
  end
end
