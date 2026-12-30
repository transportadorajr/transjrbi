class ManifestsController < BaseController
  include CustomerOptions
  include ProductOptions
  include ReturnPath

  has_scope :by_number, as: :number
  has_scope :by_plate, as: :plate
  has_scope :by_driver, as: :driver_code
  has_scope :by_product_group, as: :product_group_id
  has_scope :by_product, as: :product_id
  has_scope :by_customer_group, as: :customer_group_id
  has_scope :by_taker, as: :customer_code
  has_scope :by_period_start, as: :start_date
  has_scope :by_period_end, as: :end_date

  def index
    authorize!(:read, :manifests)

    load_filter_options
    filtered = by_truck_group(apply_scopes(current_tenant.atua_manifests.active.not_canceled.not_rejected.not_superseded.with_transport_documents))
    manifests = Atua::Manifest.with_trip_totals(filtered).preload(route_documents: { transport_document: [:driver, { taker: :customer_group }] })
    @groups = Dashboard::ListingGroups.for_manifests(filtered, dimension: params[:dimension], net: can?(:read, :freight_expenses))

    @manifests = listing_page(apply_sort(manifests, Atua::Manifest.arel_table[:issued_on].desc.nulls_last, id: :desc, except: manifest_sort_exceptions))

    respond_with_listing(orientation: :landscape, xlsx: -> { Export::Sheet.for(@manifests, name: t('.title'), except: manifest_export_exceptions) })
  end

  def customer_options
    authorize!(:read, :manifests)

    load_customer_options
    render 'transport_documents/customer_options'
  end

  def product_options
    authorize!(:read, :manifests)

    load_product_options
    render 'product_options/show'
  end

  def show
    authorize!(:read, :manifests)

    @manifest = Atua::Manifest.with_trip_totals(current_tenant.atua_manifests.active.with_transport_documents)
      .preload(:empty_leg_disregarded_by, empty_leg_reviews: :user, route_documents: :transport_document,
                                          empty_leg: %i[origin destination previous_manifest previous_transport_document]).find(params.expect(:id))
    @documents = @manifest.documents.active.without_internal_taker.preload(:transport_document).order(:transport_document_number)
    load_trip_expenses
    load_net_freight
  end

  def disregard_empty_leg
    authorize!(:update, :empty_legs)

    manifest = current_tenant.atua_manifests.trips.find(params.expect(:id))
    redirect_after_empty_leg_change(manifest, manifest.validate_disregard_empty_leg(current_user))
  end

  def regard_empty_leg
    authorize!(:update, :empty_legs)

    manifest = current_tenant.atua_manifests.trips.find(params.expect(:id))
    redirect_after_empty_leg_change(manifest, manifest.validate_regard_empty_leg)
  end

  private

  def redirect_after_empty_leg_change(manifest, changed)
    if changed
      redirect_to manifest_path(manifest, return_to: return_origin), notice: t('.success')
    else
      redirect_to manifest_path(manifest, return_to: return_origin), alert: manifest.errors.full_messages.to_sentence
    end
  end

  def manifest_sort_exceptions
    can?(:read, :freight_expenses) ? [] : %w[net_per_km net_per_hour]
  end

  def manifest_export_exceptions
    can?(:read, :freight_expenses) ? [] : %w[net net_per_km net_per_hour]
  end

  def load_filter_options
    @drivers = current_tenant.atua_transport_documents.drivers
    @truck_groups = current_tenant.truck_groups.activated.where(remaining_axles: false).order(:name)
    @product_groups = current_tenant.product_groups.groups.activated.order(:name)
    load_product_options
    @customer_groups = current_tenant.customer_groups.activated.order(:name)
  end

  def by_truck_group(manifests)
    TruckGroupFilter.new(@truck_groups, params[:truck_group_id]).apply(manifests)
  end

  def load_trip_expenses
    internal = can?(:read, :freight_expenses)
    atua = can?(:read, :expenses)
    return unless internal || atua

    @trip_expenses = TripExpenses.for(manifest_transport_documents, internal:, atua:)
  end

  def load_net_freight
    return unless can?(:read, :freight_expenses)

    @net_freight = NetFreight.for(manifest_transport_documents, missing_documents_freight: @manifest.missing_documents_freight)
    @net_cents_by_document = manifest_transport_documents.with_freight_totals.to_h { |document| [document.id, document.net_cents] }
  end

  def manifest_transport_documents
    @manifest.transport_documents.without_ce.merge(Atua::ManifestDocument.active)
  end
end
