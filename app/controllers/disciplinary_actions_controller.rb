class DisciplinaryActionsController < BaseController
  include HrFeature

  has_scope :by_name, as: :name
  has_scope :by_company_type, as: :company_type
  has_scope :by_kind_type, as: :kind_type
  has_scope :by_period_start, as: :start_date
  has_scope :by_period_end, as: :end_date

  before_action :set_disciplinary_action, only: %i[edit update destroy]

  def index
    authorize!(:read, :disciplinary_actions)

    disciplinary_actions = apply_scopes(current_tenant.disciplinary_actions.joins(:employee).preload(:employee))
    @counts = disciplinary_actions.counts_by_kind
    @disciplinary_actions = listing_page(apply_sort(disciplinary_actions, occurred_on: :desc, id: :desc))

    respond_with_listing(orientation: :landscape, xlsx: @disciplinary_actions)
  end

  def new
    authorize!(:create, :disciplinary_actions)

    @disciplinary_action_form = DisciplinaryActionForm.new(tenant: current_tenant, employee_id: params[:employee_id], occurred_on: Date.current)
  end

  def edit
    authorize!(:update, :disciplinary_actions)

    @disciplinary_action_form = DisciplinaryActionForm.for_disciplinary_action(@disciplinary_action)
  end

  def create
    authorize!(:create, :disciplinary_actions)

    @disciplinary_action_form = DisciplinaryActionForm.new(tenant: current_tenant, **disciplinary_action_params)

    if @disciplinary_action_form.save
      redirect_to disciplinary_actions_path, notice: t('.success')
    else
      flash.now[:alert] = @disciplinary_action_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :disciplinary_actions)

    @disciplinary_action_form = DisciplinaryActionForm.for_disciplinary_action(@disciplinary_action)
    @disciplinary_action_form.assign_attributes(disciplinary_action_params.except(:employee_id))

    if @disciplinary_action_form.save
      redirect_to disciplinary_actions_path, notice: t('.success')
    else
      flash.now[:alert] = @disciplinary_action_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:destroy, :disciplinary_actions)

    @disciplinary_action.destroy!
    redirect_to disciplinary_actions_path, notice: t('.success'), status: :see_other
  end

  private

  def set_disciplinary_action
    @disciplinary_action = current_tenant.disciplinary_actions.preload(:employee).find(params.expect(:id))
  end

  def disciplinary_action_params
    params.expect(disciplinary_action: %i[employee_id kind_type occurred_on reason notes suspension_days suspension_start_on]).to_h.symbolize_keys
  end
end
