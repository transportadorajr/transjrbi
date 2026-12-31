class FreightSplitRulesController < BaseController
  include Activation

  has_scope :by_name, as: :name
  has_scope :by_customer_group, as: :customer_group_id
  has_scope :by_status, as: :status

  before_action :set_freight_split_rule, only: %i[show edit update destroy activate deactivate]

  def index
    authorize!(:read, :freight_split_rules)

    rules = current_tenant.freight_split_rules
    counted_rules = apply_scopes(rules, params.except(:status))

    @freight_split_rules = listing_page(apply_sort(apply_scopes(rules).preload(:customer_group), :name, { valid_month: :desc }, :id))
    @customer_groups = current_tenant.customer_groups.where(id: rules.select(:customer_group_id)).order(:name)
    @total_count = counted_rules.count
    @active_count = counted_rules.activated.count
    @deactivated_count = counted_rules.not_activated.count

    respond_with_listing(pdf: false, xlsx: @freight_split_rules)
  end

  def show
    authorize!(:read, :freight_split_rules)

    splits = @freight_split_rule.freight_splits
    @splits_count = splits.count
    @fleet_total = Money.from_cents(splits.sum(:fleet_amount_cents))
    @international_total = Money.from_cents(splits.sum(:international_amount_cents))
  end

  def new
    authorize!(:create, :freight_split_rules)

    @freight_split_rule_form = FreightSplitRuleForm.new(tenant: current_tenant)
  end

  def edit
    authorize!(:update, :freight_split_rules)

    @freight_split_rule_form = FreightSplitRuleForm.for_freight_split_rule(@freight_split_rule)
  end

  def create
    authorize!(:create, :freight_split_rules)

    @freight_split_rule_form = FreightSplitRuleForm.new(tenant: current_tenant, **freight_split_rule_params)

    if @freight_split_rule_form.save
      redirect_to freight_split_rule_path(@freight_split_rule_form.freight_split_rule), notice: t('.success')
    else
      flash.now[:alert] = @freight_split_rule_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :freight_split_rules)

    @freight_split_rule_form = FreightSplitRuleForm.for_freight_split_rule(@freight_split_rule)
    @freight_split_rule_form.assign_attributes(freight_split_rule_params)

    if @freight_split_rule_form.save
      redirect_to freight_split_rule_path(@freight_split_rule), notice: t('.success')
    else
      flash.now[:alert] = @freight_split_rule_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:destroy, :freight_split_rules)

    @freight_split_rule.destroy!
    FreightExpenses::CalculateJob.perform_later(current_tenant.id)
    redirect_to freight_split_rules_path, notice: t('.success')
  end

  private

  def activation_form
    FreightSplitRuleForm.for_freight_split_rule(@freight_split_rule)
  end

  def set_freight_split_rule
    @freight_split_rule = current_tenant.freight_split_rules.find(params.expect(:id))
  end

  def freight_split_rule_params
    params.expect(freight_split_rule: %i[customer_group_id name origin_city origin_state recipient_terms valid_month rate rate_target_type
                                         international_plate international_driver_name active])
  end
end
