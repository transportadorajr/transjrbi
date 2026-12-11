require 'delegate'

class Menu < SimpleDelegator
  class << self
    def find_and_wrap(namespace, *path, **)
      wrap(dig(namespace, *path)[:menus], **)
    end

    def sidebar(namespace)
      return find_and_wrap(namespace) unless namespace == :app

      find_and_wrap(:logistics) + [module_group(:maintenance, :'wrench-adjustable', MaintenanceOrder::FEATURE),
                                   module_group(:hr, :'person-vcard', Hr::FEATURE)] + find_and_wrap(:app)
    end

    def dig(namespace, *path)
      initial = menus_config[namespace].is_a?(Hash) ? menus_config[namespace] : { menus: menus_config[namespace] }
      path.reduce(initial) { |parent, name| parent[:menus].find { |m| m[:name] == name } }
    end

    def menus_config
      @menus_config ||= YAML.load_file(Rails.root.join('config', 'menu.yml'))['shared'].with_indifferent_access
    end

    def wrap(menus, **)
      return unless menus

      menus.map { |menu| Menu.new(**menu.with_indifferent_access, **) }
    end

    private

    def module_group(namespace, icon, feature)
      logistics_urls = menus_config[:logistics].flat_map { |menu| menu[:menus] || [menu] }.pluck(:url)
      menus = menus_config[namespace].flat_map { |menu| menu[:menus] || [menu] }.reject { |menu| logistics_urls.include?(menu[:url]) }

      Menu.new(name: :"#{namespace}_module", icon:, feature:, menus:)
    end
  end

  def initialize(**menu)
    super(menu.with_indifferent_access)
  end

  def name
    I18n.t(self[:name], scope: :menus)
  end

  def menus
    Menu.wrap(self[:menus]) || []
  end

  def url
    self[:url] || { action: self[:name], id: self[:record] }.compact
  end

  def icon
    self[:icon]
  end

  def controllers
    Array(self[:controllers] || self[:controller])
  end

  def data
    self[:data]
  end

  def feature
    self[:feature]
  end

  def resource
    self[:resource]
  end

  def show?(ability = nil)
    feature_enabled? && authorized?(ability) && (menus.empty? || menus.any? { |menu| menu.show?(ability) })
  end

  def landing(ability)
    return unless show?(ability)
    return self if menus.empty?

    menus.lazy.filter_map { |menu| menu.landing(ability) }.first
  end

  private

  def authorized?(ability)
    return true if resource.blank?

    ability.present? && ability.can?(action, subject)
  end

  def action
    (self[:action] || :read).to_sym
  end

  def subject
    resource.to_s.match?(/\A[A-Z]/) ? resource.to_s.constantize : resource.to_sym
  end

  def feature_enabled?
    feature.blank? || Flipper.enabled?(feature, Current.tenant)
  end
end
