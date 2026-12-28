module Evolution
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_key
    encrypts :instance_token
    encrypts :webhook_token

    enum :connection_status_type, %i[connecting open closed].index_with(&:to_s), prefix: :connection, validate: { allow_nil: true }

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    class << self
      def ready?(tenant)
        account = find_by(tenant:)

        account.present? && account.configured? && account.instance_token.present?
      end

      def disconnected?(tenant)
        !ready?(tenant) || find_by(tenant:).connection_closed?
      end

      def for_webhook(token, instance_name:)
        return if token.blank? || instance_name.blank?

        where(instance_name:).find_each.find { |account| account.webhook_token_matches?(token) }
      end
    end

    def webhook_token_matches?(token)
      webhook_token.present? && ActiveSupport::SecurityUtils.secure_compare(token, webhook_token)
    end

    def configured?
      server_configured? && instance_name.present?
    end

    def server_configured?
      url.present? && api_key.present?
    end
  end
end

# == Schema Information
#
# Table name: evolution_accounts
#
#  id                     :bigint           not null, primary key
#  api_key                :text
#  connection_changed_at  :datetime
#  connection_lost_at     :datetime
#  connection_reported_at :datetime
#  connection_status_type :enum
#  health_failed_at       :datetime
#  health_notified_at     :datetime
#  instance_name          :string
#  instance_token         :text
#  url                    :string
#  webhook_token          :text
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_evolution_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
