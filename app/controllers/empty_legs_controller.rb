class EmptyLegsController < BaseController
  include ReturnPath

  has_scope :by_trip_start, as: :start_date, default: -> { Date.current.beginning_of_month.iso8601 }
  has_scope :by_trip_end, as: :end_date
  has_scope :by_plate, as: :plate
  has_scope :by_loading_macro_region, as: :macro_region_id
  has_scope :by_customer_group, as: :customer_group_id
  has_scope :by_min_distance, as: :min_distance
  has_scope :by_review, as: :review

  def index
    authorize!(:read, :empty_legs)

    filtered = apply_scopes(current_tenant.empty_legs.of_own_fleet(current_tenant.own_fleet).with_next_trip)
    legs = filtered.calculated.with_loading_macro_region.with_review_flag.preload(:origin, :destination, :next_manifest, :next_transport_document)

    @dashboard = Dashboard::EmptyLegs.new(filtered)
    @empty_legs = listing_page(apply_sort(legs, EmptyLeg.arel_table[:distance_km].desc, id: :desc))
    @regions = listing_page(@dashboard.regions, param_name: :regions_page)
    @start_date = params.fetch(:start_date, Date.current.beginning_of_month.iso8601)
    load_filter_options

    respond_with_listing(pdf: false, xlsx: -> { Export::Sheet.for(@empty_legs, name: t('.title'), except: EmptyLeg::EXPORT_EXCEPTIONS) })
  end

  def show
    authorize!(:read, :empty_legs)

    @empty_leg = current_tenant.empty_legs.with_loading_macro_region
      .preload(:origin, :destination, :next_manifest, :previous_manifest, :next_transport_document, :previous_transport_document).find(params.expect(:id))
    @repeated_manifests = @empty_leg.repeated_manifests
    @reviews = @empty_leg.reviews.preload(:user)
  end

  private

  def load_filter_options
    @macro_regions = current_tenant.macro_regions.order(:state, :name)
    @customer_groups = current_tenant.customer_groups.activated.order(:name)
  end
end
