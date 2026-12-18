class VehicleComponentChangesController < BaseController
  include MaintenanceFeature

  has_scope :by_plate, as: :plate
  has_scope :by_component_type, as: :component_type
  has_scope :by_source, as: :source

  before_action :set_change, only: %i[edit update]

  def index
    authorize!(:read, :vehicle_component_changes)

    changes = apply_scopes(current_tenant.vehicle_component_changes).preload(:created_by, :atua_expense)
    @changes = listing_page(apply_sort(changes, changed_on: :desc, id: :desc))

    respond_with_listing(pdf: false, xlsx: @changes)
  end

  def new
    authorize!(:create, :vehicle_component_changes)

    @change_form = VehicleComponentChangeForm.new(tenant: current_tenant, changed_on: Time.zone.today, plate: params[:plate],
                                                  component_type: params[:component_type].presence || 'oil')
    @change_form.interval_km = @change_form.suggested_interval_km if @change_form.plate.present?
  end

  def edit
    authorize!(:update, :vehicle_component_changes)

    @change_form = VehicleComponentChangeForm.for_change(@change)
  end

  def create
    authorize!(:create, :vehicle_component_changes)

    @change_form = VehicleComponentChangeForm.new(tenant: current_tenant, created_by: current_user, **change_params)

    if @change_form.save
      redirect_to vehicle_component_changes_path, notice: t('.success')
    else
      flash.now[:alert] = @change_form.errors.full_messages.to_sentence
      render :new, status: :unprocessable_content
    end
  end

  def update
    authorize!(:update, :vehicle_component_changes)

    @change_form = VehicleComponentChangeForm.for_change(@change)
    @change_form.assign_attributes(change_params)

    if @change_form.save
      redirect_to vehicle_component_changes_path, notice: t('.success')
    else
      flash.now[:alert] = @change_form.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_change
    @change = current_tenant.vehicle_component_changes.find(params.expect(:id))
  end

  def change_params
    params.expect(vehicle_component_change: VehicleComponentChangeForm::PERMITTED_ATTRIBUTES)
  end
end
