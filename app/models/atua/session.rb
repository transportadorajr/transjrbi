module Atua
  class Session < ApplicationRecord
    belongs_to :tenant

    encrypts :cookies

    validates :base_url, :username, :cookies, presence: true
    validates :tenant_id, uniqueness: true

    class << self
      def cookies_for(tenant, configuration)
        session = find_by(tenant:, base_url: configuration.base_url, username: configuration.username)

        session ? JSON.parse(session.cookies) : {}
      end

      def store(tenant, configuration, cookies)
        upsert({ tenant_id: tenant.id, base_url: configuration.base_url, username: configuration.username, cookies: cookies.to_json }, unique_by: :tenant_id)
      end

      def discard(tenant)
        where(tenant:).delete_all
      end
    end
  end
end

# == Schema Information
#
# Table name: atua_sessions
#
#  id         :bigint           not null, primary key
#  base_url   :string           not null
#  cookies    :text             not null
#  username   :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  tenant_id  :bigint           not null
#
# Indexes
#
#  index_atua_sessions_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
