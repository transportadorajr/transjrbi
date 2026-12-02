class Ability
  include CanCan::Ability

  MAINTENANCE_RESOURCES = %i[maintenance maintenance_orders workshop_employees suppliers maintenance_parts maintenance_services
                             vehicle_component_changes component_change_alerts vehicles].freeze
  MAINTENANCE_MODULE_RESOURCES = (MAINTENANCE_RESOURCES - %i[vehicles]).freeze
  HR_RESOURCES = %i[hr hr_pendencies employees job_positions work_schedules vacations risk_assessments life_insurances emergency_contacts
                    time_cards disciplinary_actions].freeze

  class << self
    def resources_outside_maintenance
      Resource.activated.pluck(:slug).map(&:to_sym) - MAINTENANCE_MODULE_RESOURCES
    end

    def logistics_resources
      resources_outside_maintenance - HR_RESOURCES - HostModule.access_slugs
    end
  end

  def initialize(user, resources: nil)
    return unless user

    @resources = resources

    can %i[read update], User, id: user.id

    access_privileges(user)

    return if user.operator?

    can %i[read create update], User, tenant_id: user.tenant_id
    can :deactivate, User, tenant_id: user.tenant_id
    cannot :deactivate, User, user_type: 'owner'
    cannot :deactivate, User, id: user.id
    return unless user.owner?

    can :confirm, User, tenant_id: user.tenant_id, confirmed_at: nil
    resource_privileges
  end

  private

  def access_privileges(user)
    user.accesses.where(resource: Resource.activated).preload(:resource).find_each do |access|
      can(access.abilities, access.resource_symbol) if access.abilities.any? && resource_allowed?(access.resource_symbol)
    end
  end

  def resource_privileges
    owner_slugs.select { |slug| resource_allowed?(slug) }.each { |slug| can(:manage, slug) }
  end

  def owner_slugs
    Resource.activated.pluck(:slug).map(&:to_sym) | HostModule.access_slugs
  end

  def resource_allowed?(slug)
    @resources.nil? || @resources.include?(slug)
  end
end
