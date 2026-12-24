module Whatsapp
  class Account < ApplicationRecord
    belongs_to :tenant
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
