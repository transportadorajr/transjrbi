module Logistics
  class WorkSchedulesController < BaseController
    include HrFeature

    has_scope :by_name, as: :name
    has_scope :by_company_type, as: :company_type
    has_scope :by_area_type, as: :area_type, default: JobPosition.area_types[:driver]

    def index
      authorize!(:read, :logistics_absences)

      @schedule = Dashboard::WorkSchedule.new(tenant: current_tenant, week: params[:week])
      @rows = listing_page(@schedule.rows(apply_sort(apply_scopes(@schedule.employees), :name, :id)))
    end
  end
end
