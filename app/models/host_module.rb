HostModule = Data.define(:key, :subdomain, :resources, :feature, :access) do
  class << self
    def all
      @all ||= [
        new(key: :app, subdomain: Transjrbi::APP_SUBDOMAIN, resources: nil, feature: nil, access: :app),
        new(key: :logistics, subdomain: Transjrbi::LOGISTICS_SUBDOMAIN, resources: -> { Ability.logistics_resources }, feature: nil, access: nil),
        new(key: :maintenance, subdomain: Transjrbi::MAINTENANCE_SUBDOMAIN, resources: Ability::MAINTENANCE_RESOURCES, feature: MaintenanceOrder::FEATURE,
            access: :maintenance),
        new(key: :hr, subdomain: Transjrbi::HR_SUBDOMAIN, resources: Ability::HR_RESOURCES, feature: Hr::FEATURE, access: :hr),
        new(key: :docs, subdomain: Transjrbi::DOCS_SUBDOMAIN, resources: [], feature: nil, access: nil),
      ]
    end

    def find_by_subdomain(subdomain)
      all.find { |host_module| host_module.subdomain == subdomain }
    end

    def access_slugs
      all.filter_map(&:access)
    end
  end

  def enabled?(tenant)
    feature.nil? || Flipper.enabled?(feature, tenant)
  end

  def allowed_resources
    resources.respond_to?(:call) ? resources.call : resources
  end

  def access_required?
    access.present?
  end

  def host
    "#{subdomain}.#{Rails.application.config.x.domain}"
  end

  def return_target?
    key != :docs
  end
end
