class ExpensesController < BaseController
  has_scope :by_plate, as: :plate
  has_scope :by_history, as: :history
  has_scope :by_allocation, as: :allocation
  has_scope :by_payee_name, as: :payee
  has_scope :by_period_start, as: :start_date
  has_scope :by_period_end, as: :end_date

  def index
    authorize!(:read, :expenses)

    expenses = current_tenant.atua_expenses.active

    @expenses = listing_page(apply_sort(apply_scopes(expenses).preload(:cost_object), Atua::Expense.arel_table[:posted_at].desc.nulls_last, id: :desc))
    @histories = expenses.where.not(history_code: nil).distinct.order(:history_name, :history_code).pluck(:history_name, :history_code)

    respond_with_listing(orientation: :landscape, xlsx: @expenses)
  end

  def show
    authorize!(:read, :expenses)

    @expense = current_tenant.atua_expenses.active.preload(:cost_object, allocations: :transport_document).find(params.expect(:id))
  end
end
