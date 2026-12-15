module Docs
  class BaseController < ::BaseController
    layout 'docs'

    private

    def not_found!
      raise ActionController::RoutingError, 'Not Found'
    end
  end
end
