class CargoShipmentForwardingsController < BaseController
  has_scope :by_customer_name, as: :customer_name
  has_scope :by_origin_macro_region, as: :macro_region_id
  has_scope :loading_from, as: :loading_from, default: -> { Date.current.iso8601 }
  has_scope :loading_until, as: :loading_until

  before_action :set_paper_trail_whodunnit
  before_action :set_cargo_shipment, only: %i[edit update]

  def index
    authorize!(:read, :cargo_shipments)

    @cargo_shipments = listing_page(apply_sort(apply_scopes(current_tenant.cargo_shipments.open).preload(:origin_city), :loading_on, :id))
    @macro_regions = current_tenant.macro_regions.where(id: current_tenant.cities.select(:macro_region_id)).order(:name)
  end

  def edit
    authorize!(:update, :cargo_shipments)

    @assignment_form = CargoShipmentAssignmentForm.for_cargo_shipment(@cargo_shipment)
  end

  def update
    authorize!(:update, :cargo_shipments)

    @assignment_form = CargoShipmentAssignmentForm.new(cargo_shipment: @cargo_shipment, **assignment_params)

    if @assignment_form.save
      redirect_to cargo_shipment_path(@cargo_shipment), notice: t(@cargo_shipment.forwarded? ? '.success' : '.opened')
    else
      flash.now[:alert] = @assignment_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_cargo_shipment
    @cargo_shipment = current_tenant.cargo_shipments.not_canceled.find(params.expect(:id))
  end

  def assignment_params
    params.expect(cargo_shipment_assignment: %i[employee_id plate forwarding_note change_reason_type change_reason_note])
  end
end
