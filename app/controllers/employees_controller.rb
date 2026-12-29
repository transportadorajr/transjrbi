class EmployeesController < BaseController
  include HrFeature
  include Activation

  has_scope :by_name, as: :name
  has_scope :by_company_type, as: :company_type
  has_scope :by_work_schedule_type, as: :work_schedule_type
  has_scope :by_status, as: :status

  before_action :set_employee, only: %i[show edit update activate deactivate]

  def index
    authorize!(:read, :employees)

    @employees = listing_page(apply_sort(apply_scopes(current_tenant.employees.preload(:driver, :job_position)), :name, :id))
  end

  def show
    authorize!(:read, :employees)

    @vacation_periods = listing_page(VacationPeriod.recent_for_employee(@employee).reverse, param_name: :periods_page)
    @risk_assessments = listing_page(@employee.risk_assessments.order(:provider_type), param_name: :risk_assessments_page)
    @emergency_contacts = listing_page(@employee.emergency_contacts, param_name: :emergency_contacts_page)
    @disciplinary_actions = listing_page(@employee.disciplinary_actions.order(occurred_on: :desc, id: :desc),
                                         param_name: :disciplinary_actions_page)
    @life_insurance = @employee.life_insurances.covered_on(Date.current).preload(:life_insurance_policy).first
  end

  def new
    authorize!(:create, :employees)

    @employee_form = EmployeeForm.new(tenant: current_tenant)
  end

  def edit
    authorize!(:update, :employees)

    @employee_form = EmployeeForm.for_employee(@employee)
  end

  def create
    authorize!(:create, :employees)

    @employee_form = EmployeeForm.new(tenant: current_tenant, **employee_params)

    if @employee_form.save
      redirect_to employee_path(@employee_form.employee), notice: t('.success')
    else
      flash.now[:alert] = @employee_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :employees)

    @employee_form = EmployeeForm.for_employee(@employee)
    @employee_form.assign_attributes(employee_params)

    if @employee_form.save
      redirect_to employee_path(@employee), notice: t('.success')
    else
      flash.now[:alert] = @employee_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  private

  def activation_form
    EmployeeForm.for_employee(@employee)
  end

  def set_employee
    @employee = current_tenant.employees.preload(:driver, :workshop_employee, :job_position).find(params.expect(:id))
  end

  def employee_params
    params.expect(
      employee: %i[name nickname legal_id company_type registration job_position_id cost_center gender_type born_on admitted_on
                   first_experience_days work_schedule_type fixed_day_off_type workshop_employee_id in_cargo_shipments active],
    )
  end
end
