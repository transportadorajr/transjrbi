class R2FilesController < BaseController
  def show
    path = R2::DiskClient.find(params.expect(:token), tenant: current_tenant)
    raise ActionController::RoutingError, I18n.t('r2.errors.file_not_found') unless path

    send_file path, type: R2::DiskClient.content_type(path), disposition: :inline
  end
end
