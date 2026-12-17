class R2FilesController < BaseController
  def show
    file = R2::DiskClient.find(params.expect(:token), tenant: current_tenant)
    raise ActionController::RoutingError, I18n.t('r2.errors.file_not_found') unless file

    send_data file.content, type: file.content_type, filename: file.filename, disposition: :inline
  end
end
