class AnticipationRatesController < BaseController
  has_scope :by_customer_group, as: :customer_group_id

  before_action :set_anticipation_rate, only: %i[show edit update destroy]

  def index
    authorize!(:read, :anticipation_rates)

    anticipation_rates = apply_scopes(current_tenant.anticipation_rates).preload(:customer_group).joins(:customer_group)
    @anticipation_rates = listing_page(apply_sort(anticipation_rates, CustomerGroup.arel_table[:name], valid_from: :desc, id: :desc))
    @current_anticipation_rate_ids = current_tenant.anticipation_rates.in_force.ids
    @customer_groups = current_tenant.customer_groups.where(id: current_tenant.anticipation_rates.select(:customer_group_id)).order(:name)
    anticipations = current_tenant.freight_expenses.anticipation
    @expenses_count = anticipations.count
    @expenses_total = Money.from_cents(anticipations.sum(:amount_cents))
  end

  def show
    authorize!(:read, :anticipation_rates)

    @current_anticipation_rate_ids = current_tenant.anticipation_rates.in_force.ids
    @expenses_count = @anticipation_rate.freight_expenses.count
    @expenses_total = Money.from_cents(@anticipation_rate.freight_expenses.sum(:amount_cents))
  end

  def new
    authorize!(:create, :anticipation_rates)

    @anticipation_rate_form = AnticipationRateForm.new(tenant: current_tenant, valid_from: Date.current)
  end

  def edit
    authorize!(:update, :anticipation_rates)

    @anticipation_rate_form = AnticipationRateForm.for_anticipation_rate(@anticipation_rate)
  end

  def create
    authorize!(:create, :anticipation_rates)

    @anticipation_rate_form = AnticipationRateForm.new(tenant: current_tenant, **anticipation_rate_params)

    if @anticipation_rate_form.save
      redirect_to anticipation_rate_path(@anticipation_rate_form.anticipation_rate), notice: t('.success')
    else
      flash.now[:alert] = @anticipation_rate_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :anticipation_rates)

    @anticipation_rate_form = AnticipationRateForm.for_anticipation_rate(@anticipation_rate)
    @anticipation_rate_form.assign_attributes(anticipation_rate_params)

    if @anticipation_rate_form.save
      redirect_to anticipation_rate_path(@anticipation_rate), notice: t('.success')
    else
      flash.now[:alert] = @anticipation_rate_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:destroy, :anticipation_rates)

    @anticipation_rate.destroy!
    FreightExpenses::CalculateJob.perform_later(current_tenant.id)

    redirect_to anticipation_rates_path, notice: t('.success')
  end

  private

  def set_anticipation_rate
    @anticipation_rate = current_tenant.anticipation_rates.find(params.expect(:id))
  end

  def anticipation_rate_params
    params.expect(anticipation_rate: %i[customer_group_id valid_from percentage])
  end
end
