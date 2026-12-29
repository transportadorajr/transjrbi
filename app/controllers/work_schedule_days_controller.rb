class WorkScheduleDaysController < BaseController
  include HrFeature

  before_action :set_work_schedule_day, only: %i[show destroy]

  def show
    authorize!(:read, :work_schedules)

    @attachments = @work_schedule_day.certificate_attachments.ordered.to_a
    @attachment_form = MedicalCertificateAttachmentForm.new(tenant: current_tenant, work_schedule_day: @work_schedule_day)
    render formats: :turbo_stream
  end

  def new
    authorize!(:create, :work_schedules)

    employee = current_tenant.employees.find(params.expect(:employee_id))
    @day_form = WorkScheduleDayForm.for_employee(current_tenant, employee, entry_date)
    render formats: :turbo_stream
  end

  def create
    authorize!(:create, :work_schedules)

    @day_form = WorkScheduleDayForm.new(tenant: current_tenant, uploaded_by: current_user, **day_params)

    if @day_form.save
      redirect_to entry_week_path(@day_form.start_on), notice: t('.success'), status: :see_other
    else
      render formats: :turbo_stream, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:destroy, :work_schedules)

    WorkSchedules::DestroyDayCommand.call(@work_schedule_day)

    redirect_back_or_to work_schedules_path(week: @work_schedule_day.date.iso8601), notice: t('.success'), status: :see_other
  rescue R2::Error => e
    redirect_back_or_to work_schedules_path(week: @work_schedule_day.date.iso8601), alert: e.message, status: :see_other
  end

  private

  def set_work_schedule_day
    @work_schedule_day = current_tenant.work_schedule_days.preload(:employee, :city).find(params.expect(:id))
  end

  def entry_date
    Date.iso8601(params[:date].to_s)
  rescue Date::Error
    Date.current
  end

  def entry_week_path(date)
    entry_week = Dashboard::WorkSchedule.new(tenant: current_tenant, week: date.iso8601)
    referer = url_from(request.referer)
    return work_schedules_path(week: entry_week.week_start.iso8601) if referer.nil?

    uri = URI.parse(referer)
    query = Rack::Utils.parse_nested_query(uri.query)
    return referer if Dashboard::WorkSchedule.new(tenant: current_tenant, week: query['week']).week_start == entry_week.week_start

    "#{uri.path}?#{query.except('page').merge('week' => entry_week.week_start.iso8601).to_query}"
  end

  def day_params
    params.expect(work_schedule_day: [:employee_id, :kind_type, :start_on, :end_on, :city_id, :leave_reason_type, :notes,
                                      { certificate_files: [] }]).to_h.symbolize_keys
  end
end
