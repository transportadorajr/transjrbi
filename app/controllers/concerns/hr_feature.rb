module HrFeature
  extend ActiveSupport::Concern

  included do
    before_action :require_hr_feature
  end

  private

  def require_hr_feature
    raise ActionController::RoutingError, 'Not Found' unless Flipper.enabled?(Hr::FEATURE, current_tenant)
  end
end
