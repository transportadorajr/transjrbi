class VehicleStopsController < BaseController
  LISTED_PERIOD = 30.days

  has_scope :arrived_from, default: -> { LISTED_PERIOD.ago.to_date.iso8601 }
  has_scope :arrived_until
  has_scope :by_customer_name, as: :customer_name
  has_scope :by_plate, as: :plate
  has_scope :by_kind, as: :kind

  before_action :set_vehicle_stop, only: %i[edit update]

  def index
    authorize!(:read, :cargo_shipments)

    stops = apply_scopes(current_tenant.vehicle_stops.classified)

    @count = stops.count
    @averages = stops.average_durations
    @vehicle_stops = listing_page(apply_sort(stops.preload(:adjusted_by), arrived_at: :desc, id: :desc))

    respond_with_listing(pdf: false, xlsx: -> { Export::Sheet.for(@vehicle_stops, name: t('.title'), except: VehicleStop::EXPORT_EXCEPTIONS) })
  end

  def new
    authorize!(:update, :cargo_shipments)

    @vehicle_stop_form = VehicleStopForm.new(tenant: current_tenant, user: current_user)
  end

  def edit
    authorize!(:update, :cargo_shipments)

    @vehicle_stop_form = VehicleStopForm.for_vehicle_stop(@vehicle_stop, user: current_user)
  end

  def create
    authorize!(:update, :cargo_shipments)

    @vehicle_stop_form = VehicleStopForm.new(tenant: current_tenant, user: current_user, **vehicle_stop_params)

    if @vehicle_stop_form.save
      redirect_to vehicle_stops_path, notice: t('.success')
    else
      flash.now[:alert] = @vehicle_stop_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :cargo_shipments)

    @vehicle_stop_form = VehicleStopForm.for_vehicle_stop(@vehicle_stop, user: current_user)
    @vehicle_stop_form.assign_attributes(vehicle_stop_params)

    if @vehicle_stop_form.save
      redirect_to vehicle_stops_path, notice: t('.success')
    else
      flash.now[:alert] = @vehicle_stop_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_vehicle_stop
    @vehicle_stop = current_tenant.vehicle_stops.classified.finished.find(params.expect(:id))
  end

  def vehicle_stop_params
    params.expect(vehicle_stop: VehicleStopForm::STOP_ATTRIBUTES)
  end
end
