class WhatsappConnectionsController < BaseController
  def show
    no_store

    device = current_user.whatsapp_device
    @connection = Whatsapp::CheckConnectionCommand.call(device) if device&.registered?
  rescue Whatsapp::Error => e
    Rails.error.report(e)
  end
end
