class Ability
  include CanCan::Ability

  MAINTENANCE_RESOURCES = %i[maintenance maintenance_orders workshop_employees suppliers maintenance_parts maintenance_services
                             vehicle_component_changes component_change_alerts vehicles whatsapp_conversations].freeze
  MAINTENANCE_MODULE_RESOURCES = (MAINTENANCE_RESOURCES - %i[vehicles whatsapp_conversations]).freeze
  HR_RESOURCES = %i[hr hr_pendencies employees job_positions work_schedules vacations risk_assessments life_insurances emergency_contacts
                    time_cards disciplinary_actions].freeze
  APP_ONLY_RESOURCES = %i[gerensat_docs integrations copilot_connection copilot_contacts copilot_faqs copilot_metrics].freeze

  class << self
    def resources_outside_maintenance
      Resource.activated.pluck(:slug).map(&:to_sym) - MAINTENANCE_MODULE_RESOURCES
    end

    def logistics_resources
      resources_outside_maintenance - HR_RESOURCES - APP_ONLY_RESOURCES - HostModule.access_slugs
    end
  end

  def initialize(user, resources: nil)
    return unless user

    @resources = resources

    can %i[read update], User, id: user.id

    access_privileges(user)

    return unless user.manages_users?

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
      abilities = granted_abilities(user, access)
      can(abilities, access.resource_symbol) if abilities.any? && resource_allowed?(access.resource_symbol)
    end
  end

  def granted_abilities(user, access)
    return access.abilities & Access::READ_ABILITIES if user.tv?

    access.abilities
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
