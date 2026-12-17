class MaintenanceOrderAttachmentsController < BaseController
  include MaintenanceFeature

  before_action :set_maintenance_order
  before_action :set_attachment, only: %i[show destroy]
  before_action :require_attachable_order, only: :destroy

  def show
    authorize!(:read, :maintenance_orders)

    redirect_to r2_client.url(key: @attachment.key), allow_other_host: true
  rescue R2::Error => e
    redirect_to maintenance_order_path(@maintenance_order), alert: e.message
  end

  def create
    authorize!(:update, :maintenance_orders)

    form = MaintenanceOrderAttachmentForm.new(maintenance_order: @maintenance_order, uploaded_by: current_user, **attachment_params)

    if form.save
      redirect_to attachments_path, notice: t('.success', count: form.uploaded_count), status: :see_other
    else
      redirect_to attachments_path, alert: form.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def destroy
    authorize!(:update, :maintenance_orders)

    Gallery::DestroyItemCommand.call(@attachment, client: r2_client)
    redirect_to attachments_path, notice: t('.success'), status: :see_other
  rescue R2::Error => e
    redirect_to attachments_path, alert: e.message, status: :see_other
  end

  private

  def attachments_path
    maintenance_order_path(@maintenance_order, anchor: 'attachments')
  end

  def r2_client
    R2::Client.for(current_tenant)
  end

  def require_attachable_order
    return if @maintenance_order.attachable?

    redirect_to attachments_path, alert: t('maintenance_order_attachments.locked'), status: :see_other
  end

  def set_maintenance_order
    @maintenance_order = current_tenant.maintenance_orders.find(params.expect(:maintenance_order_id))
  end

  def set_attachment
    @attachment = @maintenance_order.attachments.find(params.expect(:id))
  end

  def attachment_params
    params.fetch(MaintenanceOrderAttachmentForm.model_name.param_key, {}).permit(*MaintenanceOrderAttachmentForm::PERMITTED_ATTRIBUTES)
  end
end
