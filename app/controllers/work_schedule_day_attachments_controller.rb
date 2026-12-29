class WorkScheduleDayAttachmentsController < BaseController
  include HrFeature

  before_action :set_work_schedule_day
  before_action :set_attachment, only: %i[show destroy]

  def show
    authorize!(:read, :work_schedules)

    redirect_to r2_client.url(key: @attachment.key), allow_other_host: true
  rescue R2::Error => e
    redirect_to schedule_path, alert: e.message
  end

  def create
    authorize!(:create, :work_schedules)

    @attachment_form = MedicalCertificateAttachmentForm.new(tenant: current_tenant, work_schedule_day: @work_schedule_day,
                                                            uploaded_by: current_user, **attachment_params)

    if @attachment_form.save
      redirect_back_or_to schedule_path, notice: t('.success'), status: :see_other
    else
      render formats: :turbo_stream, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:destroy, :work_schedules)

    Gallery::DestroyItemCommand.call(@attachment, client: r2_client)
    redirect_back_or_to schedule_path, notice: t('.success'), status: :see_other
  rescue R2::Error => e
    redirect_back_or_to schedule_path, alert: e.message, status: :see_other
  end

  private

  def set_work_schedule_day
    @work_schedule_day = current_tenant.work_schedule_days.find(params.expect(:work_schedule_day_id))
  end

  def set_attachment
    @attachment = @work_schedule_day.certificate_attachments.find(params.expect(:id))
  end

  def schedule_path
    work_schedules_path(week: @work_schedule_day.date.iso8601)
  end

  def r2_client
    R2::Client.for(current_tenant)
  end

  def attachment_params
    params.fetch(:medical_certificate_attachment, {}).permit(files: []).to_h.symbolize_keys
  end
end
