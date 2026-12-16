module Atua
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :password
    encrypts :device_cookie
    encrypts :device_hash

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    def configured?
      url.present? && username.present? && password.present?
    end
  end
end

# == Schema Information
#
# Table name: atua_accounts
#
#  id            :bigint           not null, primary key
#  device_cookie :text
#  device_hash   :text
#  password      :text
#  url           :string
#  username      :string
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  tenant_id     :bigint           not null
#
# Indexes
#
#  index_atua_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
