module EmployeesHelper
  EMPLOYEE_EXPERIENCE_STATUS_KINDS = { in_progress: :warning, finished: :success }.freeze
  EMPLOYEE_SEVERANCE_STATUS_KINDS = { paid: :success, pending: :warning, overdue: :danger }.freeze

  def employees_menu(employee)
    menus = []

    menus << employee_show_menu(employee) if can?(:read, :employees)
    menus << employee_edit_menu(employee) if can?(:update, :employees)
    menus << activation_menu(employee, active: employee.activated?) if can?(:update, :employees)

    menus
  end

  def employee_status_badge(employee)
    if employee.activated?
      status_badge(t('employees.status.active'), kind: :success)
    else
      status_badge(t('employees.status.inactive'), kind: :danger)
    end
  end

  def employee_legal_id(employee)
    return t('employees.show.no_legal_id') if employee.legal_id.blank?

    employee.legal_id.sub(/\A(\d{3})(\d{3})(\d{3})(\d{2})\z/, '\1.\2.\3-\4')
  end

  def employee_date(date)
    date ? l(date) : t('tax.blank')
  end

  def employee_driver_code(employee)
    employee.driver_code || t('employees.show.no_driver')
  end

  def employee_fixed_day_off(employee)
    if employee.fixed_day_off_type
      employee.fixed_day_off_type_name
    elsif employee.effective_fixed_day_off_type
      t('employees.show.fixed_day_off_from_job_position', day: job_position_fixed_day_off(employee.job_position))
    else
      t('employees.show.no_fixed_day_off')
    end
  end

  def employee_workshop_employee_name(employee)
    employee.workshop_employee&.name || t('employees.show.no_workshop_employee')
  end

  def employee_in_cargo_shipments(employee)
    t(employee.in_cargo_shipments? ? :listed : :not_listed, scope: 'employees.show.cargo_shipments')
  end

  def employee_company_type_options
    options_for_select(Employee.enum_options_for_select(:company_type), params[:company_type])
  end

  def employee_work_schedule_type_options
    options_for_select(Employee.enum_options_for_select(:work_schedule_type), params[:work_schedule_type])
  end

  def employee_status_options
    options_for_select(Employee.statuses, params[:status])
  end

  def employee_workshop_employee_options(employee_form)
    employee_form.available_workshop_employees.map { |workshop_employee| [workshop_employee.name, workshop_employee.id] }
  end

  def employee_job_position_options(employee_form)
    employee_form.available_job_positions.map { |job_position| [job_position.name, job_position.id] }
  end

  def employee_job_position_name(employee)
    employee.job_position_name || t('employees.show.no_job_position')
  end

  def employee_form_url(employee_form)
    employee_form.persisted? ? employee_path(employee_form.employee) : employees_path
  end

  def employee_form_submit_label(employee_form)
    t("helpers.submit.employee.#{employee_form.persisted? ? :update : :create}")
  end

  def employee_create_button
    create_button(t('employees.index.new_employee')) if can?(:create, :employees)
  end

  def employee_edit_button(employee)
    return unless can?(:update, :employees)

    link_to edit_employee_path(employee), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:pencil, class: 'me-2'), t('employees.show.edit')])
    end
  end

  def employee_vacation_periods_card(employee, periods)
    return unless can?(:read, :vacations)

    render 'employees/vacation_periods', employee:, periods:
  end

  def employee_vacation_periods_subtitle(employee)
    return t('employees.vacation_periods.without_admission') unless employee.admitted_on

    t('employees.vacation_periods.subtitle', years: VacationPeriod::LOOKBACK_YEARS)
  end

  def employee_new_vacation_button(employee)
    return unless can?(:create, :vacations) && employee.admitted_on

    link_to new_vacation_path(employee_id: employee.id), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:sun, class: 'me-2'), t('employees.vacation_periods.new_vacation')])
    end
  end

  def employee_risk_assessments_card(employee, risk_assessments)
    return unless can?(:read, :risk_assessments)

    render 'employees/risk_assessments', employee:, risk_assessments:
  end

  def employee_disciplinary_actions_card(employee, disciplinary_actions)
    return unless can?(:read, :disciplinary_actions)

    render 'employees/disciplinary_actions', employee:, disciplinary_actions:
  end

  def employee_new_disciplinary_action_button(employee)
    return unless can?(:create, :disciplinary_actions)

    link_to new_disciplinary_action_path(employee_id: employee.id), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:'exclamation-octagon', class: 'me-2'), t('employees.disciplinary_actions.new_disciplinary_action')])
    end
  end

  def employee_life_insurance_card(employee, life_insurance)
    return unless can?(:read, :life_insurances)
    return render('employees/life_insurance', life_insurance:) if life_insurance

    render 'employees/no_life_insurance' unless employee.third_party_driver?
  end

  def employee_new_risk_assessment_button(employee)
    return unless can?(:create, :risk_assessments)

    link_to new_risk_assessment_path(employee_id: employee.id), class: 'btn btn-outline-secondary btn-round' do
      safe_join([icon(:'shield-check', class: 'me-2'), t('employees.risk_assessments.new_risk_assessment')])
    end
  end

  def employee_second_experience_hint(employee_form)
    days = employee_form.second_experience_days
    return t('employees.form.no_experience_extension', total: Employee::EXPERIENCE_TOTAL_DAYS) unless days.positive?

    t('employees.form.second_experience_hint', count: days, total: Employee::EXPERIENCE_TOTAL_DAYS)
  end

  def employee_experience_period(days, ends_on)
    return t('employees.admission.period_days', count: days) unless ends_on

    t('employees.admission.period', count: days, date: l(ends_on))
  end

  def employee_second_experience_period(employee)
    return t('employees.admission.no_extension') unless employee.second_experience_days.positive?

    employee_experience_period(employee.second_experience_days, employee.second_experience_ends_on)
  end

  def employee_experience_status_badge(employee)
    status = employee.experience_status
    return t('employees.admission.without_admission') unless status

    status_badge(t("employees.admission.status.#{status}"), kind: EMPLOYEE_EXPERIENCE_STATUS_KINDS.fetch(status))
  end

  def employee_dismissal_card(employee)
    return unless employee.dismissed?

    render 'employees/dismissal', employee:
  end

  def employee_severance_status_badge(employee)
    status = employee.severance_status

    status_badge(t("employees.dismissal.status.#{status}"), kind: EMPLOYEE_SEVERANCE_STATUS_KINDS.fetch(status))
  end

  def employee_severance_due_hint(dismissal_form)
    due_on = dismissal_form.severance_due_on
    return t('employees.dismissals.modal.severance_hint', days: Employee::SEVERANCE_PAYMENT_DAYS) unless due_on

    t('employees.dismissals.modal.severance_due_hint', date: l(due_on))
  end

  def employee_dismissal_button(employee)
    return unless can?(:update, :employees)

    label = employee.dismissed? ? t('employees.show.edit_dismissal') : t('employees.show.dismiss')
    link_to edit_employee_dismissal_path(employee), class: 'btn btn-outline-danger btn-round', data: { turbo_stream: true } do
      safe_join([icon(:'person-dash', class: 'me-2'), label])
    end
  end

  private

  def employee_show_menu(employee)
    Menu.new(name: :show, record: employee, url: employee_path(employee), icon: :eye)
  end

  def employee_edit_menu(employee)
    Menu.new(name: :edit, record: employee, url: edit_employee_path(employee), icon: :pencil)
  end
end
