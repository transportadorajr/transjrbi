class MaintenanceOrderAttachmentsController < BaseController
  include MaintenanceFeature

  before_action :set_maintenance_order
  before_action :set_attachment
  before_action :require_editable_order, only: :destroy

  def show
    authorize!(:read, :maintenance_orders)

    redirect_to r2_client.url(key: @attachment.key), allow_other_host: true
  rescue R2::Error => e
    redirect_to maintenance_order_path(@maintenance_order), alert: e.message
  end

  def destroy
    authorize!(:update, :maintenance_orders)

    Gallery::DestroyItemCommand.call(@attachment, client: r2_client)
    redirect_to edit_attachments_path, notice: t('.success'), status: :see_other
  rescue R2::Error => e
    redirect_to edit_attachments_path, alert: e.message, status: :see_other
  end

  private

  def edit_attachments_path
    edit_maintenance_order_path(@maintenance_order, anchor: 'attachments')
  end

  def r2_client
    R2::Client.for(current_tenant)
  end

  def require_editable_order
    return if @maintenance_order.editable?

    redirect_to maintenance_order_path(@maintenance_order), alert: t('maintenance_orders.locked'), status: :see_other
  end

  def set_maintenance_order
    @maintenance_order = current_tenant.maintenance_orders.find(params.expect(:maintenance_order_id))
  end

  def set_attachment
    @attachment = @maintenance_order.attachments.find(params.expect(:id))
  end
end
