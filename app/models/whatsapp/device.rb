module Whatsapp
  class Device < ApplicationRecord
    belongs_to :tenant
    belongs_to :user

    has_many :messages, dependent: :delete_all

    encrypts :api_token

    validates :user_id, uniqueness: true
    validates :external_id, uniqueness: true, allow_nil: true
    validates :api_token, presence: true, if: :external_id?

    def registered?
      external_id.present?
    end
  end
end

# == Schema Information
#
# Table name: whatsapp_devices
#
#  id          :bigint           not null, primary key
#  api_token   :text
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  external_id :string
#  tenant_id   :bigint           not null
#  user_id     :bigint           not null
#
# Indexes
#
#  index_whatsapp_devices_on_external_id  (external_id) UNIQUE
#  index_whatsapp_devices_on_tenant_id    (tenant_id)
#  index_whatsapp_devices_on_user_id      (user_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (user_id => users.id)
#
