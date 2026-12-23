module Atua
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :password
    encrypts :device_cookie
    encrypts :device_hash
    encrypts :mailbox_password

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    after_update :discard_session, if: :saved_change_to_password?

    def configured?
      url.present? && username.present? && password.present?
    end

    def mailbox_configured?
      mailbox_address.present? && mailbox_password.present? && mailbox_sender.present?
    end

    private

    def discard_session
      Session.discard(tenant)
    end
  end
end

# == Schema Information
#
# Table name: atua_accounts
#
#  id               :bigint           not null, primary key
#  device_cookie    :text
#  device_hash      :text
#  mailbox_address  :string
#  mailbox_password :text
#  mailbox_sender   :string
#  password         :text
#  url              :string
#  username         :string
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  tenant_id        :bigint           not null
#
# Indexes
#
#  index_atua_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
