module LogisticsHelper
  def logistics_work_schedule_week_path(week_start)
    logistics_work_schedules_path(request.query_parameters.except('page').merge('week' => week_start.iso8601))
  end

  def logistics_absence_month_path(month)
    logistics_absences_path(request.query_parameters.except('page', 'upcoming_page').merge('month' => month.strftime('%Y-%m')))
  end

  def logistics_area_type_options
    options_for_select(JobPosition.enum_options_for_select(:area_type), params.fetch(:area_type, JobPosition.area_types[:driver]))
  end
end
