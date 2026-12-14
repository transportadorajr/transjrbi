class WhatsappDevicesController < BaseController
  def show
    @device = current_user.whatsapp_device
  end

  def create
    Whatsapp::ConnectDeviceCommand.call(current_user)

    redirect_to whatsapp_device_path, status: :see_other
  rescue Whatsapp::Error => e
    redirect_with_failure(e)
  end

  def destroy
    device = current_user.whatsapp_device
    Whatsapp::DisconnectDeviceCommand.call(device) if device

    redirect_to whatsapp_device_path, notice: t('.success'), status: :see_other
  rescue Whatsapp::Error => e
    redirect_with_failure(e)
  end

  private

  def redirect_with_failure(error)
    Rails.error.report(error)

    redirect_to whatsapp_device_path, alert: t('.failure'), status: :see_other
  end
end
