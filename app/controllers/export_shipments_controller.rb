class ExportShipmentsController < BaseController
  PERMITTED_ATTRIBUTES = %i[sender_type recipient_type product_type arrived_on departed_on weight_tons plate trailer_plate employee_id
                            national_invoice_numbers argentine_toll customs_cost].freeze

  has_scope :arrived_from
  has_scope :arrived_until
  has_scope :by_sender, as: :sender
  has_scope :by_recipient, as: :recipient
  has_scope :by_country, as: :country
  has_scope :by_product, as: :product
  has_scope :by_status, as: :status

  before_action :set_export_shipment, only: %i[show edit update cancel reopen]

  def index
    authorize!(:read, :export_shipments)

    shipments = current_tenant.export_shipments
    counted = apply_scopes(shipments, params.except(:status))

    @export_shipments = listing_page(apply_sort(apply_scopes(shipments).preload(:employee, :created_by), arrived_on: :desc, id: :desc))
    @counts = { total: counted.count, at_terminal: counted.at_terminal.count, departed: counted.departed.count, canceled: counted.canceled.count }

    respond_with_listing(orientation: :landscape, xlsx: -> { helpers.export_shipments_xlsx_sheet(@export_shipments) })
  end

  def show
    authorize!(:read, :export_shipments)
  end

  def new
    authorize!(:create, :export_shipments)

    @export_shipment_form = ExportShipmentForm.new(tenant: current_tenant, arrived_on: Date.current)
  end

  def edit
    authorize!(:update, :export_shipments)

    @export_shipment_form = ExportShipmentForm.for_export_shipment(@export_shipment)
  end

  def create
    authorize!(:create, :export_shipments)

    @export_shipment_form = ExportShipmentForm.new(tenant: current_tenant, user: current_user, **export_shipment_params)

    if @export_shipment_form.save
      redirect_to export_shipment_path(@export_shipment_form.export_shipment), notice: t('.success')
    else
      flash.now[:alert] = @export_shipment_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :export_shipments)

    @export_shipment_form = ExportShipmentForm.for_export_shipment(@export_shipment)
    @export_shipment_form.assign_attributes(export_shipment_params)

    if @export_shipment_form.save
      redirect_to export_shipment_path(@export_shipment), notice: t('.success')
    else
      flash.now[:alert] = @export_shipment_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  def cancel
    authorize!(:update, :export_shipments)

    if @export_shipment.validate_cancel
      redirect_to export_shipment_path(@export_shipment), notice: t('.success'), status: :see_other
    else
      redirect_to export_shipment_path(@export_shipment), alert: @export_shipment.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def reopen
    authorize!(:update, :export_shipments)

    if @export_shipment.validate_reopen
      redirect_to export_shipment_path(@export_shipment), notice: t('.success'), status: :see_other
    else
      redirect_to export_shipment_path(@export_shipment), alert: @export_shipment.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def set_export_shipment
    @export_shipment = current_tenant.export_shipments.find(params.expect(:id))
  end

  def export_shipment_params
    params.expect(export_shipment: [*PERMITTED_ATTRIBUTES, *(:freight if can?(:update, :cargo_shipment_freight))])
  end
end
