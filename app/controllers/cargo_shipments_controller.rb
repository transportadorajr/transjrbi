class CargoShipmentsController < BaseController
  LISTED_ASSOCIATIONS = %i[origin_city employee customer negotiator operator created_by].freeze
  PERMITTED_ATTRIBUTES = %i[customer_code order_number origin_city_id suggested_origin_city_id destination_city destination_state loading_on delivery_on delivery_time
                            weight_tons sender_name recipient_name unloading_contact_name unloading_contact_phone negotiator_id operator_id notes prioritized
                            change_reason_type change_reason_note].freeze

  has_scope :by_customer_name, as: :customer_name
  has_scope :by_order_number, as: :order_number
  has_scope :by_origin_macro_region, as: :macro_region_id
  has_scope :loading_from, as: :loading_from, default: -> { Date.current.iso8601 }
  has_scope :loading_until, as: :loading_until
  has_scope :by_negotiator, as: :negotiator_id
  has_scope :by_operator, as: :operator_id
  has_scope :by_status, as: :status

  before_action :set_paper_trail_whodunnit
  before_action :set_cargo_shipment, only: %i[show edit update cancellation cancel reopen]

  def index
    authorize!(:read, :cargo_shipments)

    shipments = current_tenant.cargo_shipments
    counted = apply_scopes(shipments, params.except(:status))

    @cargo_shipments = listing_page(apply_sort(apply_scopes(shipments).preload(*LISTED_ASSOCIATIONS), :loading_on, :id))
    @macro_regions = current_tenant.macro_regions.where(id: current_tenant.cities.select(:macro_region_id)).order(:name)
    @staff = CargoShipment.staff_of(current_tenant)
    @counts = { total: counted.count, open: counted.open.count, forwarded: counted.forwarded.count, canceled: counted.canceled.count }
    @supply = Dashboard::CargoSupply.new(tenant: current_tenant, macro_region_id: params[:macro_region_id])
    @trucks = listing_page(@supply.rows, param_name: :trucks_page)

    @traceability = CargoShipmentTraceability.new(@cargo_shipments)

    respond_with_listing(orientation: :landscape, xlsx: -> { helpers.cargo_shipments_xlsx_sheets(@cargo_shipments, @trucks) })
  end

  def forwarding
    authorize!(:update, :cargo_shipments)

    @forwarding_form = CargoShipmentForwardingForm.new(tenant: current_tenant, employee_id: params[:employee_id],
                                                       macro_region_id: params[:macro_region_id])
    @forwarding_form.plate = @forwarding_form.supply_row&.plate || params[:plate].presence
    raise ActiveRecord::RecordNotFound if @forwarding_form.supply_row.nil?

    render formats: :turbo_stream
  end

  def forward
    authorize!(:update, :cargo_shipments)

    @forwarding_form = CargoShipmentForwardingForm.new(tenant: current_tenant, **forwarding_params)

    if @forwarding_form.save
      redirect_back_or_to cargo_shipments_path, notice: t('.success', customer: @forwarding_form.cargo_shipment.customer_name), status: :see_other
    else
      render formats: :turbo_stream, status: :unprocessable_content
    end
  end

  def show
    authorize!(:read, :cargo_shipments)

    respond_to do |format|
      format.html { load_history }
      format.pdf { render_loading_order }
    end
  end

  def new
    authorize!(:create, :cargo_shipments)

    @cargo_shipment_form = CargoShipmentForm.new(tenant: current_tenant, loading_on: Date.current)
  end

  def origin_city
    authorize!(:create, :cargo_shipments)

    @cargo_shipment_form = CargoShipmentForm.new(tenant: current_tenant, **origin_city_params)
    @cargo_shipment_form.suggest_origin_city
  end

  def edit
    authorize!(:update, :cargo_shipments)

    @cargo_shipment_form = CargoShipmentForm.for_cargo_shipment(@cargo_shipment)
  end

  def create
    authorize!(:create, :cargo_shipments)

    @cargo_shipment_form = CargoShipmentForm.new(tenant: current_tenant, user: current_user, **cargo_shipment_params)

    if @cargo_shipment_form.save
      redirect_to cargo_shipment_path(@cargo_shipment_form.cargo_shipment), notice: t('.success')
    else
      flash.now[:alert] = @cargo_shipment_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :cargo_shipments)

    @cargo_shipment_form = CargoShipmentForm.for_cargo_shipment(@cargo_shipment)
    @cargo_shipment_form.assign_attributes(cargo_shipment_params)

    if @cargo_shipment_form.save
      redirect_to cargo_shipment_path(@cargo_shipment), notice: t('.success')
    else
      flash.now[:alert] = @cargo_shipment_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  def cancellation
    authorize!(:update, :cargo_shipments)

    @cancellation_form = CargoShipmentCancellationForm.new(cargo_shipment: @cargo_shipment)

    render formats: :turbo_stream
  end

  def cancel
    authorize!(:update, :cargo_shipments)

    @cancellation_form = CargoShipmentCancellationForm.new(cargo_shipment: @cargo_shipment, **cancellation_params)

    if @cancellation_form.save
      redirect_to cargo_shipment_path(@cargo_shipment), notice: t('.success')
    elsif @cargo_shipment.canceled?
      redirect_to cargo_shipment_path(@cargo_shipment), alert: @cancellation_form.errors.full_messages.to_sentence
    else
      render cancellation_params.empty? ? :cancellation : :cancel, formats: :turbo_stream, status: :unprocessable_content
    end
  end

  def reopen
    authorize!(:update, :cargo_shipments)

    if @cargo_shipment.validate_reopen
      redirect_to cargo_shipment_path(@cargo_shipment), notice: t('.success')
    else
      redirect_to cargo_shipment_path(@cargo_shipment), alert: @cargo_shipment.errors.full_messages.to_sentence
    end
  end

  private

  def set_cargo_shipment
    @cargo_shipment = current_tenant.cargo_shipments.find(params.expect(:id))
  end

  def load_history
    history = CargoShipmentHistory.new(@cargo_shipment, freight: can?(:read, :cargo_shipment_freight))
    @history = listing_page(history.rows)
    @traceability = CargoShipmentTraceability.new([@cargo_shipment])
  end

  def render_loading_order
    return redirect_to(cargo_shipment_path(@cargo_shipment), alert: t('.pdf.canceled')) if @cargo_shipment.canceled?

    render typst: nil, filename: t('.pdf.filename', id: @cargo_shipment.id)
  end

  def forwarding_params
    params.expect(cargo_shipment_forwarding: %i[employee_id cargo_shipment_id macro_region_id plate trailer_plate])
  end

  def cancellation_params
    return {} unless params.key?(:cargo_shipment_cancellation)

    params.expect(cargo_shipment_cancellation: %i[change_reason_type change_reason_note])
  end

  def cargo_shipment_params
    params.expect(cargo_shipment: [*PERMITTED_ATTRIBUTES, *freight_attributes, { axles: [], body_type: [] }])
  end

  def origin_city_params
    params.expect(cargo_shipment: %i[customer_code origin_city_id suggested_origin_city_id])
  end

  def freight_attributes
    can?(:update, :cargo_shipment_freight) ? %i[freight_rate_type freight_rate freight_total] : []
  end
end
