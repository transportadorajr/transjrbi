module Whatsapp
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_token
    encrypts :webhook_token
    encrypts :admin_token

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    class << self
      def webhook_token_valid?(token, client_id:)
        return false if token.blank?

        accounts_for_webhook(client_id).find_each.any? { |account| account.webhook_token_matches?(token) }
      end

      private

      def accounts_for_webhook(client_id)
        tenant_id = Device.where(external_id: client_id).pick(:tenant_id) if client_id.present?
        tenant_id ? where(tenant_id:) : all
      end
    end

    def webhook_token_matches?(token)
      webhook_token.present? && ActiveSupport::SecurityUtils.secure_compare(token, webhook_token)
    end

    def configured?
      api_token.present? && webhook_token.present?
    end

    def api_url
      url.presence || Whatsapp::DEFAULT_URL
    end
  end
end

# == Schema Information
#
# Table name: whatsapp_accounts
#
#  id            :bigint           not null, primary key
#  admin_token   :text
#  api_token     :text
#  url           :string
#  webhook_token :text
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  tenant_id     :bigint           not null
#
# Indexes
#
#  index_whatsapp_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
