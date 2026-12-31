module Evolution
  class Instance < ApplicationRecord
    include Activatable
    include Sortable

    DEFAULT_INSTANCE_NAME = 'copiloto-jr'.freeze

    sortable :name

    belongs_to :tenant

    time_based_flag :default, scheduled: false

    encrypts :instance_token
    encrypts :webhook_token

    enum :mode_type, %i[copilot team].index_with(&:to_s), prefix: :mode, validate: true
    enum :connection_status_type, %i[connecting open closed].index_with(&:to_s), prefix: :connection, validate: { allow_nil: true }

    validates :name, :instance_name, presence: true
    validates :instance_name, uniqueness: { scope: :tenant_id }
    validates :tenant_id, uniqueness: { conditions: -> { default } }, if: :default?
    validates :mode_type, inclusion: { in: %w[copilot] }, if: :default?
    validates :activated_at, presence: true, if: :default?

    scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
    scope :by_mode_type, ->(mode_type) { where(mode_type:) }

    class << self
      def statuses
        {
          I18n.t('copilot.numbers.status.active') => :active,
          I18n.t('copilot.numbers.status.inactive') => :deactivated,
        }
      end

      def default_for(tenant)
        default.find_by(tenant:) if tenant
      end

      def find_or_build_default(tenant)
        default_for(tenant) || new(
          tenant:, name: I18n.t('evolution.default_instance'), instance_name: DEFAULT_INSTANCE_NAME, mode_type: :copilot, default: true,
        )
      end

      def ready?(tenant)
        default_for(tenant)&.provisioned? || false
      end

      def disconnected?(tenant)
        instance = default_for(tenant)

        !instance&.provisioned? || instance.connection_closed?
      end

      def for_webhook(token, instance_name:)
        return if token.blank? || instance_name.blank?

        where(instance_name:).find_each.find { |instance| instance.webhook_token_matches?(token) }
      end
    end

    def account
      tenant.evolution_account
    end

    def situation
      return :inactive unless activated?
      return :failed if health_notified_at?
      return connection_lost_at? ? :reconnecting : :waiting if connection_connecting?

      connection_open? ? :open : :closed
    end

    def default_allowed?
      activated? && mode_copilot? && !default?
    end

    def provisioned?
      instance_token.present? && Evolution.configured?(tenant)
    end

    def webhook_token_matches?(token)
      webhook_token.present? && ActiveSupport::SecurityUtils.secure_compare(token, webhook_token)
    end
  end
end

# == Schema Information
#
# Table name: evolution_instances
#
#  id                     :bigint           not null, primary key
#  activated_at           :datetime
#  connection_changed_at  :datetime
#  connection_lost_at     :datetime
#  connection_reported_at :datetime
#  connection_status_type :enum
#  default_at             :datetime
#  health_failed_at       :datetime
#  health_notified_at     :datetime
#  instance_name          :string           not null
#  instance_token         :text
#  mode_type              :enum             default("team"), not null
#  name                   :string           not null
#  webhook_token          :text
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_evolution_instances_on_default_of_tenant            (tenant_id) UNIQUE WHERE (default_at IS NOT NULL)
#  index_evolution_instances_on_tenant_id_and_instance_name  (tenant_id,instance_name) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
