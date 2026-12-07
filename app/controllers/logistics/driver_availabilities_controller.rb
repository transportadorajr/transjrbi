module Logistics
  class DriverAvailabilitiesController < BaseController
    include HrFeature

    has_scope :by_name, as: :name
    has_scope :by_company_type, as: :company_type

    def index
      authorize!(:read, :driver_availability)

      @availability = Dashboard::DriverAvailability.new(tenant: current_tenant, date: params[:date])
      rows = @availability.rows(apply_sort(apply_scopes(@availability.employees), :name, :id))
      @counts = @availability.counts(rows)
      @unlinked_on_trip_count = @availability.unlinked_on_trip_count
      @rows = listing_page(@availability.with_status(rows, params[:status]))

      respond_with_listing(pdf: false, xlsx: -> { helpers.driver_availability_xlsx_sheet(@availability, @rows) })
    end
  end
end
