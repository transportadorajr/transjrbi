module Logistics
  class AbsencesController < BaseController
    include HrFeature

    def index
      authorize!(:read, :logistics_absences)

      @calendar = Dashboard::Absences.new(tenant: current_tenant, month: params[:month],
                                          area_type: params.fetch(:area_type, JobPosition.area_types[:driver]))
      @absences = listing_page(@calendar.absences)
      @upcoming_absences = listing_page(@calendar.upcoming_absences, param_name: :upcoming_page)
    end
  end
end
