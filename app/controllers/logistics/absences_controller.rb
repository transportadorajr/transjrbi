module Logistics
  class AbsencesController < BaseController
    include HrFeature

    has_scope :by_area_type, as: :area_type, default: JobPosition.area_types[:driver]

    def index
      authorize!(:read, :logistics_absences)

      @calendar = Dashboard::Absences.new(tenant: current_tenant, month: params[:month], employees: apply_scopes(current_tenant.employees))
      @absences = listing_page(@calendar.absences)
      @upcoming_absences = listing_page(@calendar.upcoming_absences, param_name: :upcoming_page)
    end
  end
end
