module Docs
  class BaseController < ::BaseController
    ORIGIN_SESSION_KEY = :docs_origin_subdomain

    layout 'docs'

    prepend_before_action :remember_origin
    helper_method :origin_host

    private

    def remember_origin
      origin = HostModule.find_by_subdomain(params[:from].to_s)
      session[ORIGIN_SESSION_KEY] = origin.subdomain if origin&.return_target?
    end

    def origin_host
      origin = HostModule.find_by_subdomain(session[ORIGIN_SESSION_KEY])
      origin&.return_target? ? origin.host : Rails.application.config.x.logistics_host
    end

    def not_found!
      raise ActionController::RoutingError, 'Not Found'
    end
  end
end
